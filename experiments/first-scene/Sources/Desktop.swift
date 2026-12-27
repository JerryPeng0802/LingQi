import AppKit

private let panelSize = CGSize(width: canvas.width, height: canvas.height + 42)
private var uptime: Double { ProcessInfo.processInfo.systemUptime }

private final class CompanionPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class Stage: NSView {
    weak var host: Desktop?
    var image: CGImage?
    var message: String?
    private(set) var draws = 0
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        if let image { ctx.draw(image, in: CGRect(origin:.zero,size:canvas)); draws += 1 }
        if let message {
            let text = NSAttributedString(string:message, attributes:[
                .font: NSFont.systemFont(ofSize:13,weight:.medium),
                .foregroundColor: NSColor(srgbRed:1,green:0.97,blue:0.89,alpha:1)
            ])
            let size = text.size()
            let box = NSRect(x:(bounds.width-size.width)/2-14,y:532,width:size.width+28,height:34)
            NSColor(srgbRed:0.065,green:0.16,blue:0.21,alpha:0.94).setFill()
            NSBezierPath(roundedRect:box,xRadius:15,yRadius:15).fill()
            text.draw(at:.init(x:box.minX+14,y:box.midY-size.height/2))
        }
    }
    override func mouseDown(with event: NSEvent) { host?.press() }
    override func mouseDragged(with event: NSEvent) { host?.move(released:false) }
    override func mouseUp(with event: NSEvent) { host?.move(released:true) }
    override func rightMouseDown(with event: NSEvent) { host?.context(event) }
}

final class Desktop: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let actors: [Actor]
    private var index = 0
    private var tape: Playback
    private var motion = Motion()
    private var surface = Surface(scale:2)
    private let stage = Stage(frame: NSRect(origin:.zero,size:panelSize))
    private let menu = NSMenu()
    private var item: NSStatusItem!
    private var panel: CompanionPanel!
    private var pulse: Timer?
    private var fps = 0
    private var start = uptime
    private var pausedAt: Double?
    private var pass = false, hidden = false
    private var gesture: Gesture?
    private var anchor = CGPoint.zero, downScreen = CGPoint.zero
    private var edge: Edge?
    private var home = CGPoint.zero
    private var cursor: CGPoint?
    private var priorCursor: (CGPoint, Double)?
    private var burstUntil = 0.0
    private var demo: Job?
    private let profileSeconds: Int?
    private var probe: Timer?, meter: Meter?
    private var phaseIndex = 0, samples = 0, frames = 0
    private var nextTouch = 0.0
    private var lastLabel = ""
    private let modes = ["reading", "interaction", "hidden"]
    private var scene: Scene { tape.scene }
    private var elapsed: Double { (pausedAt ?? uptime) - start }
    private var profiling: Bool { profileSeconds != nil }

    init(actors: [Actor], demo: Job?, profile: Int?) {
        self.actors = actors; self.demo = demo; profileSeconds = profile
        tape = Playback(actors[0],outcome:demo)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel = CompanionPanel(contentRect:stage.bounds, styleMask:[.borderless,.nonactivatingPanel],
                               backing:.buffered,defer:false)
        panel.title = "灵栖 · 离线首幕"
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.isReleasedWhenClosed = false; panel.hidesOnDeactivate = false
        panel.level = .floating; panel.isMovableByWindowBackground = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.ignoresMouseEvents = true
        stage.host = self; panel.contentView = stage
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.toolTip = "灵栖 · 本地模拟，点按控制"
        item.menu = menu; menu.delegate = self; menu.autoenablesItems = false
        centerOnScreen()
        panel.orderFrontRegardless()
        start = uptime
        tick()
        if let seconds = profileSeconds {
            print("PROFILE display=\(panel.screen?.visibleFrame ?? .zero) scale=\(panel.backingScaleFactor) phase=\(seconds)s")
            fflush(stdout)
            beginProfile()
        }
    }

    private func centerOnScreen() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let box = screen.visibleFrame
        let pos = CGPoint(x:box.maxX - panelSize.width - 42, y:box.minY)
        home = pos; panel.setFrameOrigin(pos)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard panel != nil else { return }
        edge = nil; gesture = nil; centerOnScreen()
    }

    private func setRate(_ rate: Int) {
        guard rate != fps else { return }
        pulse?.invalidate(); pulse = nil; fps = rate
        guard rate != 0 else { return }
        let t = Timer(timeInterval: 1 / Double(rate), target:self, selector:#selector(tick),userInfo:nil,repeats:true)
        t.tolerance = 0.0016
        RunLoop.main.add(t,forMode:.common); pulse = t
    }

    private func local(_ screen: CGPoint) -> CGPoint {
        let pos = panel.convertPoint(fromScreen:screen)
        return CGPoint(x:pos.x,y:canvas.height - pos.y)
    }

    private func sensePointer() {
        guard !pass, !profiling, pausedAt == nil, gesture == nil else {
            cursor = nil; priorCursor = nil; return
        }
        let point = local(NSEvent.mouseLocation)
        guard (-50...350).contains(point.x), (-45...295).contains(point.y) else {
            cursor = nil; priorCursor = nil; return
        }
        let now = uptime
        if let (prev, stamp) = priorCursor {
            let distance = hypot(point.x-prev.x, point.y-prev.y)
            if distance / max(0.001, now-stamp) < 950 {
                cursor = point
                if distance > 1 { burstUntil = elapsed + 0.47 }
            } else { cursor = nil }
        }
        priorCursor = (point, now)
    }
    private func applyHitTest() {
        guard gesture == nil else { return }
        let ignore = pass || hidden || pausedAt != nil || profiling || !surface.painted(local(NSEvent.mouseLocation))
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }

    @objc private func tick() {
        guard !hidden, pausedAt == nil else { setRate(0); return }
        let t = elapsed
        tape.advance(to:t)
        if profiling && phaseIndex == 1 && t >= nextTouch {
            if Int(nextTouch.truncatingRemainder(dividingBy:4)) == 0 { tape.poke() } else { tape.stroke() }
            nextTouch = t.rounded(.down) + 2
        }
        if let e = edge, let area = panel.screen?.visibleFrame {
            let end = e.side < 0 ? area.minX : area.maxX - panelSize.width
            let x = mix(home.x,end,e.approach(t))
            panel.setFrameOrigin(.init(x:x,y:home.y))
            if t - e.start >= Edge.length { edge = nil; panel.setFrameOrigin(home) }
        }
        sensePointer()
        motion.update(scene,pointer:cursor,edge:edge)
        let scale = max(1,panel.backingScaleFactor)
        if scale != surface.scale { surface = Surface(scale:scale) }
        surface.render(motion.pose,actor:scene.actor)
        stage.image = surface.ctx.makeImage(); frames += 1
        let title = scene.approvalVisible ? "灵栖 · 待确认" : (profiling ? "灵栖 · 采样" : "灵栖")
        if lastLabel != title { item.button?.title = title; lastLabel = title }
        stage.message = caption
        stage.needsDisplay = true
        applyHitTest()
        let active = scene.beat != nil || t < burstUntil || gesture != nil || edge != nil || (profiling && phaseIndex == 1)
        setRate(active ? 30 : 12)
    }

    private var caption: String? {
        if scene.approvalVisible { return "模拟审批 · 点菜单栏「灵栖」选择" }
        if edge != nil || profiling { return nil }
        if scene.phase == .reporting { return "模拟完成 · 第二章和第五章的天气不同" }
        if scene.phase == .resting { return "已放下书 · 模拟任务已取消" }
        if demo != nil && scene.now < 7.22 {
            if let beat = scene.beat {
                if scene.phase == .lingering { return "演示 · 先等一会儿" }
                if scene.phase == .blending { return "演示 · 再看任务进展" }
                return beat.touch == .poke ? "演示 · 轻戳，抬眼回应" : "演示 · 摸摸头"
            }
            return "演示 · 正在读书"
        }
        if demo == .reading && scene.now < 10 { return "演示 · 回到刚才读到的地方" }
        return scene.now < 8 ? "轻点书页，或按住头顶左右轻抚" : nil
    }

    func press() {
        guard !pass, !profiling, !hidden, pausedAt == nil else { return }
        let screen = NSEvent.mouseLocation, point = local(screen)
        guard surface.painted(point) else { return }
        let head = motion.pose.headCenter
        gesture = Gesture(point,at:uptime,head:hypot(head.x-point.x,head.y-point.y) <= scene.actor.rig.headRadius+6)
        anchor = panel.frame.origin; downScreen = screen
        setRate(30)
    }

    func move(released: Bool) {
        guard var g = gesture else { return }
        let screen = NSEvent.mouseLocation
        let point = CGPoint(x:g.start.x + screen.x - downScreen.x,y:g.start.y - screen.y + downScreen.y)
        let event = released ? g.finish(point,at:uptime) : g.move(point,at:uptime)
        gesture = released ? nil : g
        switch event {
        case .poke,.stroke:
            demo = nil; tape.advance(to:elapsed)
            if event == .poke { tape.poke() } else { tape.stroke() }
            tick()
        case .drag:
            edge = nil
            var pos = CGPoint(x:anchor.x + screen.x - downScreen.x,y:anchor.y + screen.y - downScreen.y)
            if let box = (NSScreen.screens.first(where:{$0.frame.contains(screen)}) ?? panel.screen)?.visibleFrame {
                pos.x = clamp(pos.x,box.minX,box.maxX-panelSize.width)
                pos.y = clamp(pos.y,box.minY,box.maxY-panelSize.height)
            }
            panel.setFrameOrigin(pos); home = pos
        case .none: break
        }
        if released { applyHitTest() }
    }

    func context(_ event: NSEvent) { NSMenu.popUpContextMenu(menu,with:event,for:stage) }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ name: String, _ id: String, _ enabled: Bool = true) {
            let entry = NSMenuItem(title:name,action:#selector(choose(_:)),keyEquivalent:"")
            entry.representedObject = id; entry.target = self; entry.isEnabled = enabled
            menu.addItem(entry)
        }
        add("灵栖  0.1  ·  \(scene.actor.name)","heading",false)
        if !profiling {
            if scene.approvalVisible {
                add("同意继续阅读（模拟）","accept")
                add("拒绝并取消（模拟）","stop")
            }
            add("自由互动 · 重新读书","restart")
            let demos = NSMenu(title:"重放第一幕")
            for job in Job.allCases {
                let entry = NSMenuItem(title:job.title,action:#selector(choose(_:)),keyEquivalent:"")
                entry.representedObject = "demo-" + job.rawValue; entry.target = self
                demos.addItem(entry)
            }
            let entry = NSMenuItem(title:"重放第一幕（模拟）",action:nil,keyEquivalent:"")
            entry.submenu = demos; menu.addItem(entry)
            let live = scene.job == .reading || scene.job == .approval
            add("现在完成（模拟）","complete",live)
            add("请求确认（模拟）","approval",scene.job == .reading)
            add("停止模拟任务","stop",live)
            menu.addItem(.separator())
            add("从左边探头","left"); add("从右边探头","right")
            add("清空短期情绪","calm")
            add("切换替身 · \(actors[(index+1)%actors.count].name)","actor")
            menu.addItem(.separator())
            add(pausedAt == nil ? "暂停表演" : "恢复表演","pause")
            add(pass ? "关闭完全穿透" : "开启完全穿透","pass")
            add(hidden ? "显示角色" : "隐藏角色","hide")
            add("找回角色并恢复互动","find")
        }
        add(profiling ? "停止采样并退出" : "退出灵栖","quit")
    }

    @objc private func choose(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String else { return }
        gesture = nil
        switch id {
        case "quit": NSApp.terminate(nil); return
        case "accept": demo = nil; tape.job(.reading)
        case "complete": demo = nil; tape.job(.completed)
        case "approval": demo = nil; tape.job(.approval)
        case "stop": demo = nil; tape.job(.cancelled)
        case "calm": tape.calm()
        case "left","right":
            resume(); show(true); edge = Edge(side:id == "left" ? -1 : 1,start:elapsed)
        case "pass": pass.toggle(); cursor = nil; priorCursor = nil
        case "pause":
            if pausedAt == nil { pausedAt = uptime; setRate(0) } else { resume() }
        case "hide": show(hidden)
        case "find": edge = nil; pass = false; resume(); centerOnScreen(); show(true)
        default:
            if id == "actor" { index = (index+1) % actors.count }
            let result = Job(rawValue:String(id.dropFirst(5)))
            restart(result); show(true)
        }
        if pausedAt != nil || hidden {
            applyHitTest()
            self.item.button?.title = scene.approvalVisible ? "灵栖 · 待确认" : (hidden ? "灵栖 · 已隐藏" : "灵栖 · 暂停")
            lastLabel = ""
        } else { tick() }
    }
    private func restart(_ result: Job?) {
        edge = nil; gesture = nil; panel.setFrameOrigin(home); pausedAt = nil
        start = uptime; tape = Playback(actors[index],outcome:result); demo = result
        motion = Motion(); burstUntil = 0; priorCursor = nil; cursor = nil
    }
    private func resume() {
        if let p = pausedAt { start += uptime-p; pausedAt = nil }
    }
    private func show(_ visible: Bool) {
        hidden = !visible
        if visible { panel.orderFrontRegardless() }
        else { setRate(0); panel.orderOut(nil); cursor = nil; priorCursor = nil }
    }

    // This timer exists only in an explicit, finite profiling run.
    private func beginProfile() {
        restart(nil); nextTouch = 0
        if phaseIndex == 2 { show(false) } else { tick() }
        samples = 0; frames = 0; meter = Meter()
        let t = Timer(timeInterval:1,target:self,selector:#selector(sample),userInfo:nil,repeats:true)
        t.fireDate = Date(timeIntervalSinceNow:1)
        RunLoop.main.add(t,forMode:.common); probe = t
    }
    @objc private func sample() {
        guard let meter, let seconds = profileSeconds else { return }
        meter.sample(); samples += 1
        if samples >= seconds {
            print(meter.finish(name:modes[phaseIndex],frames:frames)); fflush(stdout)
            probe?.invalidate(); probe = nil; self.meter = nil
            phaseIndex += 1
            if phaseIndex == modes.count { NSApp.terminate(nil) } else { beginProfile() }
        }
    }
}
