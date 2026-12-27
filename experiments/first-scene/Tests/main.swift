import Foundation

// Keep checks active in optimized builds. None of these events are sent to the OS.
func check(_ condition: Bool, _ message: String, line: Int = #line) {
    if !condition {
        FileHandle.standardError.write(Data("FAIL main.swift:\(line)  \(message)\n".utf8))
        exit(1)
    }
}

func close(_ a: Double, _ b: Double, by tolerance: Double = 1e-8) -> Bool {
    abs(a - b) <= tolerance
}

func testGestures() {
    for i in 0..<10 {
        let t = Double(i)
        let start = CGPoint(x: 150 + Double(i), y: 80)
        let direction = i.isMultiple(of: 2) ? 1.0 : -1.0
        let strokePoint = CGPoint(x: start.x + direction * Double(9 + i), y: 82)
        var stroke = Gesture(start, at: t, head: true)
        check(stroke.move(strokePoint, at: t + 0.06) == .none, "early stroke #\(i)")
        check(stroke.move(start, at: t + 0.18) == .stroke, "stroke #\(i)")
        check(stroke.move(CGPoint(x: 80, y: 150), at: t + 0.24) == .none, "stroke became drag")
        check(stroke.finish(start, at: t + 0.32) == .none && stroke.owner == .stroke, "stroke also tapped")

        var tap = Gesture(start, at: t, head: i.isMultiple(of: 2))
        check(tap.move(CGPoint(x: start.x + 2, y: 81), at: t + 0.03) == .none, "tap jitter")
        check(tap.finish(start, at: t + 0.12) == .poke, "tap #\(i)")
        check(tap.finish(start, at: t + 0.13) == .none, "duplicate tap")

        var drag = Gesture(start, at: t, head: i.isMultiple(of: 2))
        let moved = CGPoint(x: start.x + direction * 12, y: start.y + 17)
        check(drag.move(moved, at: t + 0.16) == .drag, "drag #\(i)")
        check(drag.move(start, at: t + 0.34) == .drag, "drag lost ownership")
        check(drag.finish(start, at: t + 0.35) == .none && drag.owner == .drag, "drag also tapped")
    }
    var longPress = Gesture(CGPoint(x: 0, y: 0), at: 0, head: true)
    check(longPress.finish(CGPoint(x: 0, y: 0), at: 0.8) == .none, "long press became tap")
    print("PASS A01 / synthetic gestures 30 of 30   stroke 10   poke 10   drag 10   + long press ignored")
}

func testBranch(_ actor: Actor, _ outcome: Job, _ final: Phase) {
    var tape = Playback(actor, outcome: outcome)
    for (time, phase, touch) in [
        (0.0, Phase.reading, nil as Touch?), (1.6, .reacting, .poke), (2.0, .reacting, .poke),
        (2.66, .lingering, .poke), (3.1, .reacting, .stroke), (4.0, .reacting, .stroke),
        (4.36, .lingering, .stroke), (6.84, .lingering, .stroke), (6.86, .blending, .stroke),
        (7.20, .blending, .stroke), (7.22, final, nil), (8.0, final, nil)
    ] {
        tape.advance(to: time)
        let s = tape.scene
        check(s.phase == phase && s.beat?.touch == touch, "\(outcome) at \(time) got \(s.phase)")
        check(s.job == (time < 4 ? .reading : outcome), "task fact \(outcome) at \(time)")
        check(s.approvalVisible == (time >= 4 && outcome == .approval), "approval delayed or stale")
        if time >= 1.6 && time < 7.21 { check(close(s.page, 1.6), "page moved during interaction") }
        if time == 4 { check(s.beat?.bookOpen == true, "job grabbed book mid-stroke") }
    }
    let expectedPage = outcome == .reading ? 2.39 : 1.6
    check(close(tape.scene.page, expectedPage), "reading bookmark \(outcome)")
    var jumped = Playback(actor, outcome: outcome)
    jumped.advance(to: 8)
    let end = jumped.scene
    check(end.phase == final && end.job == outcome && end.beat == nil, "skipped event after frame loss")
    check(close(end.page, expectedPage) && close(end.comfort, tape.scene.comfort), "coarse clock drift")
    check(close(end.alert, tape.scene.alert), "alert depends on sample rate")
    for t in [7.0, 8.0, .nan, .infinity] { jumped.advance(to: t) }
    check(jumped.scene.now == 8 && jumped.scene.hearts == end.hearts, "invalid/repeated time advanced tape")
    print("PASS 4.00s \(outcome.rawValue)  approval=\(end.approvalVisible)  7.22s \(final.rawValue)  8.00s page=\(String(format: "%.2f", end.page))  + one-step replay")
}

func testHeartbeats(_ actor: Actor) {
    var tape = Playback(actor)
    for i in 0..<10 {
        let t = Double(i * 7)
        tape.advance(to: t)
        tape.poke()
        check(tape.scene.beat?.touch == .poke, "single poke #\(i)")
        let page = tape.scene.page
        for (elapsed, phase) in [(1.0, Phase.reacting), (1.06, .lingering), (2, .lingering),
                                 (3, .lingering), (3.54, .lingering), (3.56, .blending),
                                 (3.9, .blending), (4, .reading), (5, .reading), (6, .reading), (7, .reading)] {
            tape.advance(to: t + elapsed)
            let s = tape.scene
            check(s.phase == phase, "heartbeat interrupted poke #\(i) +\(elapsed)")
            if elapsed < 3.91 {
                check(s.beat?.started == t && close(s.page, page), "heartbeat restarted beat #\(i)")
            }
        }
        check(close(tape.scene.page - page, 3.09), "resumed at wrong line")
    }
    check(tape.scene.hearts == 70, "expected 70 heartbeats")
    tape.advance(to: 3600)
    check(tape.scene.hearts == 71, "replayed missed heartbeat backlog")
    for terminal in [Job.completed, .cancelled] {
        var s = Scene(actor)
        s.poke()
        s.receive(.approval)
        s.heartbeat()
        check(s.approvalVisible && s.hearts == 0 && s.phase == .reacting, "heartbeat cleared approval")
        s.receive(terminal)
        s.heartbeat()
        for late in Job.allCases { s.receive(late) }
        s.advance(to: 30)
        check(!s.approvalVisible && s.job == terminal && s.hearts == 0, "stale task overwrote terminal")
    }
    var manual = Playback(actor, outcome: .completed)
    manual.advance(to: 1.9)
    manual.job(.approval)
    manual.advance(to: 4.1)
    check(manual.scene.approvalVisible && manual.scene.beat?.touch == .poke, "old tape stole control")
    manual.job(.reading)
    manual.advance(to: 6.0)
    check(manual.scene.phase == .reading && !manual.scene.approvalVisible, "explicit simulated resume")
    print("PASS A02 / 10 isolated pokes   70 heartbeats   2.50s hold   0.36s blend   stale events ignored")
}

func testEmotions(_ actor: Actor, _ quiet: Actor) {
    check(actor.resolve("guard") == "guard" && quiet.resolve("guard") == "glance", "guard capability")
    check(actor.resolve("hug") == "guard" && quiet.resolve("hug") == "glance", "hug fallback")
    for a in [actor, quiet] {
        check(a.resolve("climb") == "peek" && a.resolve("unknown") == "rest", "unsupported capability")
        // The burst expires at 3s, before the old pose has finished lingering.
        var fresh = Scene(a)
        fresh.poke()
        fresh.advance(to: 3.1)
        check(fresh.phase == .lingering && fresh.pokes == 0, "expected expired burst with lingering pose")
        fresh.poke()
        check(fresh.phase == .reacting && fresh.beat?.started == 3.1 && fresh.pokes == 1,
              "lingering pose swallowed fresh tap")

        var burst = Scene(a)
        for i in 0..<100 {
            burst.advance(to: Double(i) * 0.03)
            if i.isMultiple(of: 2) { burst.poke() } else { burst.stroke() }
            check((0...1).contains(burst.alert) && (0...1).contains(burst.comfort), "unbounded mood")
        }
        burst.advance(to: 7.2)
        check(burst.beat == nil && burst.phase == .reading && burst.page > 0, "mixed burst never released")

        var s = Scene(a)
        for (index, touch) in [Touch.poke, .glance, a.characterId == actor.characterId ? .guardHand : .glance].enumerated() {
            s.advance(to: Double(index) * 0.2)
            s.poke()
            check(s.beat?.touch == touch && s.pokes == index + 1, "escalation \(a.name) #\(index)")
        }
        let deadline = s.beat?.done
        for i in 1...100 {
            s.advance(to: 0.4 + Double(i) * 0.02)
            s.poke()
            check(s.beat?.done == deadline && s.pokes == 3 && s.alert <= 1, "unbounded rapid taps")
        }
        s.advance(to: 5)
        check(s.beat == nil && s.phase == .reading, "queued tap backlog")
        let alert = s.alert
        s.stroke()
        check(s.alert < alert && s.comfort > 0 && s.pokes == 0 && s.beat?.touch == .stroke, "soothe")
        s.advance(to: 5.3)
        s.stroke()
        check(s.beat?.started == 5 && s.comfort <= 1, "stroke restarted during reaction")
        s.advance(to: 10)
        s.stroke()
        check(s.beat?.touch == .nuzzle, "identical consecutive strokes")
        s.advance(to: 120)
        check(s.alert < 0.001 && s.comfort < 0.001 && s.phase == .reading, "mood did not decay")
        s.poke()
        s.advance(to: 123)
        check(s.pokes == 0, "3s burst expiry")
        s.clearMood()
        check(s.alert == 0 && s.comfort == 0 && s.pokes == 0, "clear mood")
    }
    print("PASS A03 / \(actor.characterId) guard   \(quiet.characterId) glance   100 extra pokes each   soothe + decay + clear")
    print("PASS fresh poke at 3.10s   100 mixed inputs in 3s per actor released by 7.20s")
}

func sampleMotion(_ actor: Actor, fps: Int, outcome: Job) -> [Pose] {
    var tape = Playback(actor, outcome: outcome)
    var motion = Motion()
    var samples: [Pose] = []
    for frame in 0...(8 * fps) {
        let t = Double(frame) / Double(fps)
        tape.advance(to: t)
        motion.update(tape.scene)
        let p = motion.pose
        let values = [p.head, p.gazeX, p.gazeY, p.tilt, p.lean, p.hair, p.skirt, p.breathing, p.page]
        check(values.allSatisfy(\.isFinite), "non-finite motion at \(t)")
        check([p.book, p.read, p.eyelids, p.guardHand].allSatisfy { (0...1).contains($0) }, "weight at \(t)")
        if t >= 4 && t <= 6.84 { check(p.book > 0.99, "early book close at \(t)") }
        if t >= 4 && outcome != .reading { check(p.read < 0.02, "flashed reading at \(t)") }
        if actor.resolve("guard") != "guard" { check(p.guardHand == 0, "missing hand binding") }
        if frame % (fps / 10) == 0 { samples.append(p) }
    }
    check(samples[17].gazeY < 0 && samples[17].read > 0.17, "eyes should lead reading posture")
    if actor.resolve("guard") == "guard" {
        check(samples[22].guardHand > 0.5 && samples[33].guardHand < 0.05, "guard did not rise and release")
    }
    check(samples[33].eyelids < 0.05 && samples[33].smile > 0, "stroke response")
    let openBook = outcome == .reading || outcome == .approval
    check(close(samples[80].book, openBook ? 1 : 0, by: 0.01), "final book pose")
    check((samples[80].read > 0.99) == (outcome == .reading), "final read pose")
    return samples
}

func testMotion(_ actors: [Actor]) {
    // Compare identical input clocks. Only the near pointer should affect the gaze.
    var scene = Scene(actors[0])
    var base = Motion(), near = Motion(), far = Motion()
    for frame in 0...40 {
        scene.advance(to: Double(frame) / 30)
        base.update(scene)
        near.update(scene, pointer: frame <= 6 ? CGPoint(x: 213, y: 48) : nil)
        far.update(scene, pointer: CGPoint(x: 800, y: 600))
        check(close(base.pose.gazeX, far.pose.gazeX), "far pointer attracted gaze")
        if frame == 1 {
            let eyes = near.pose.gazeX - base.pose.gazeX
            check(eyes > 0.1 && eyes > abs(near.pose.head - base.pose.head), "head moved before gaze")
        }
    }
    check(close(near.pose.gazeX, base.pose.gazeX, by: 0.01), "gaze stuck after pointer left")
    for actor in actors {
        for outcome in Job.allCases {
            let slow = sampleMotion(actor, fps: 20, outcome: outcome)
            let fast = sampleMotion(actor, fps: 30, outcome: outcome)
            for (p, q) in zip(slow, fast) {
                check(close(p.page, q.page), "bookmark depends on fps")
                check(abs(p.head - q.head) < 0.15 && abs(p.book - q.book) < 0.12, "pose drift between rates")
            }
        }
    }
    let left = Edge(side: -1, start: 1), right = Edge(side: 1, start: 1)
    for frame in 0...240 {
        let t = Double(frame) / 30
        let l = left.pose(t), r = right.pose(t)
        check(close(l.shift, -r.shift) && close(l.lean, -r.lean) && close(l.grip, -r.grip), "edge reflection")
        check((0...1).contains(left.approach(t)) && abs(l.grip) <= 1, "edge weights")
        if t <= 1 || t >= 7.8 {
            check(close(l.shift, 0) && close(l.lean, 0) && close(l.grip, 0) && close(left.approach(t), 0), "edge release")
        }
    }
    check(left.pose(3.06).lean > 0.6 && left.pose(3.06).grip == 0, "peek before grip")
    check(left.pose(4.5).grip == 1 && right.pose(4.5).grip == -1, "bilateral grip")
    print("PASS motion / 20 vs 30 Hz   2 actors × 4 paths   finite poses   no return-to-read flash")
    print("PASS A04 / mirrored peek geometry + release only   OS click-through untested")
}

guard CommandLine.arguments.count == 2 else {
    print("Usage: first-scene-tests /path/to/actors.json")
    exit(2)
}
let actors = try Actor.read(URL(fileURLWithPath: CommandLine.arguments[1]))
guard let reader = actors.first(where: { $0.characterId == "reader-study" }),
      let quiet = actors.first(where: { $0.characterId == "quiet-study" }) else {
    print("FAIL missing test actors")
    exit(1)
}
print("LingQi V0.1 | simulated seconds, no GUI, no performance or network measurement")
testGestures()
print("TAPE 0.00 read > 1.60 poke > 2.00 heartbeat > 3.10 stroke > 4.00 job > 4.35 hold > 6.85 blend > 7.21 release")
for (job, phase) in [(Job.reading, Phase.reading), (.completed, .reporting), (.approval, .waiting), (.cancelled, .resting)] {
    testBranch(reader, job, phase)
}
testHeartbeats(reader)
testEmotions(reader, quiet)
testMotion([reader, quiet])
