import Foundation

func clamp(_ x: Double, _ lo: Double = 0, _ hi: Double = 1) -> Double { max(lo, min(x, hi)) }
func ramp(_ a: Double, _ b: Double, _ t: Double) -> Double {
    let u = clamp((t - a) / (b - a))
    return u * u * (3 - 2 * u)
}
func mix(_ x: Double, _ y: Double, _ a: Double) -> Double { x + (y - x) * a }

struct Spring {
    var x = 0.0, velocity = 0.0
    mutating func advance(_ target: Double, dt: Double, frequency: Double, damping: Double) {
        // Semi-implicit Euler, subdivided independently of render cadence.
        let n = max(1, Int(ceil(min(dt, 0.25) * 120)))
        let h = min(dt, 0.25) / Double(n)
        for _ in 0..<n {
            velocity += ((target - x) * frequency * frequency - 2 * damping * frequency * velocity) * h
            x += velocity * h
        }
    }
}

struct Edge {
    let side: Double   // -1 left, +1 right
    let start: Double
    static let length = 6.8
    func approach(_ now: Double) -> Double {
        let t = now - start
        return ramp(0, 0.85, t) - ramp(5.95, Self.length, t)
    }
    func pose(_ now: Double) -> (shift: Double, lean: Double, grip: Double) {
        let t = now - start
        let hidden = ramp(0.76, 1.52, t) - ramp(5.25, 6.03, t)
        let trial = ramp(1.5, 2.06, t) - ramp(2.06, 2.42, t)
        let lean = ramp(2.32, 3.2, t) - ramp(4.55, 5.3, t)
        let grip = ramp(2.53, 3.1, t) - ramp(4.44, 4.95, t)
        return (side * (267 * hidden - 68 * trial - 102 * lean),
                -side * (0.66 * trial + lean), -side * grip)
    }
}

struct Pose {
    var gazeX = 0.0, gazeY = 0.8, head = 0.0, lean = 0.0, tilt = 0.0
    var eyelids = 1.0, smile = 0.0, guardHand = 0.0, surprise = 0.0
    var breathing = 0.0, hair = 0.0, skirt = 0.0, read = 1.0, book = 1.0, page = 0.0
    var shift = 0.0, peek = 0.0, grip = 0.0
    var headCenter: CGPoint {
        CGPoint(x: 150 + shift + lean + head * 4 + peek * 43,
                y: 73 + breathing + read * 6 + abs(peek) * 14)
    }
}

struct Motion {
    private(set) var pose = Pose()
    private var last = 0.0
    private var hair = Spring(), hem = Spring()

    mutating func update(_ s: Scene, pointer: CGPoint? = nil, edge: Edge? = nil) {
        let t = s.now, dt = max(0, min(0.25, t - last))
        last = t
        func follow(_ x: Double, _ target: Double, _ tau: Double) -> Double {
            mix(x, target, 1 - exp(-dt / tau))
        }
        let ep = edge?.pose(t) ?? (shift: 0.0, lean: 0.0, grip: 0.0)
        var p = pose
        p.shift = ep.shift; p.peek = ep.lean; p.grip = ep.grip
        p.breathing = 1.65 * sin(1.52*t) + 0.37 * sin(2.8*t)
        p.page = s.page
        var response = 0.0, pet = 0.0, guardWeight = 0.0, dart = 0.0, surprise = 0.0
        var bookTarget = s.job == .reading || s.job == .approval ? 1.0 : 0.0
        if let b = s.beat {
            let a = t - b.started, fading = 1 - ramp(b.release, b.done, t)
            response = fading
            bookTarget = mix(bookTarget, b.bookOpen ? 1 : 0, fading)
            switch b.touch {
            case .stroke, .nuzzle:
                pet = (b.touch == .stroke ? 1 : -1) * fading
            case .poke, .glance, .guardHand:
                dart = (b.touch == .glance ? -1 : 0.48) * fading
                surprise = (1 - ramp(0.36, 0.92, a)) * fading
                let lift = b.touch == .guardHand ? 1.0 : (b.touch == .poke ? 0.76 : 0.25)
                guardWeight = ramp(0.12, 0.42, a) * (1 - 0.75*ramp(0.7, 1.15, a)) * lift * fading
                if s.actor.resolve("guard") != "guard" { guardWeight = 0 }
            }
        }
        let reading = (s.job == .reading ? 1.0 : 0.0) * (1 - response)
        let quiet = s.job == .cancelled
        let nearby = pointer.map { clamp(1 - hypot($0.x - 150, $0.y - 100) / 240) } ?? 0
        let watch = min(1, nearby * (1 - 0.48*reading) * 1.6) * (1 - abs(pet))
        let scan = (s.page / 1.95).truncatingRemainder(dividingBy: 1)
        let line = -0.65 + 1.3 * (ramp(0,0.87,scan) - ramp(0.87,1,scan))
        let gaze = reading * line + dart + (quiet ? 0.54*sin(0.8*t) : 0)
        let gx = mix(gaze, clamp(((pointer?.x ?? 150) - 150)/73, -1, 1), watch)
        let gy = mix(reading * 0.94 - 0.43 * response, clamp(((pointer?.y ?? 80) - 80)/95, -1, 1), watch)
        p.gazeX = follow(p.gazeX, clamp(gx + ep.lean, -1, 1), 0.047)
        p.gazeY = follow(p.gazeY, gy, 0.05)
        p.read = follow(p.read, reading, 0.102)
        p.head = follow(p.head, p.gazeX * 0.82 + pet*0.55, 0.116)
        p.lean = follow(p.lean, p.head * 5.6 - guardWeight * 5 + sin(0.91*t)*1.35, 0.2)
        let targetTilt = pet * 0.235 + p.head * 0.09 + sin(0.82*t)*0.028 + dart * 0.09
        p.tilt = follow(p.tilt, targetTilt * s.actor.personality.tilt + ep.lean*0.32, 0.104)
        p.guardHand = follow(p.guardHand, guardWeight, 0.062)
        p.surprise = follow(p.surprise, surprise, 0.068)
        p.book = follow(p.book, bookTarget, 0.097)
        p.smile = follow(p.smile, clamp(abs(pet)*0.85 + s.comfort*0.36 +
                           (s.phase == .reporting ? 0.55 : 0) - s.alert*0.38, -0.45, 1), 0.13)
        let cycle = t.truncatingRemainder(dividingBy: 13.4)
        let blink = [2.64, 6.02, 6.36, 11.5].map { 1 - ramp(0,0.14,abs(cycle - $0)) }.max() ?? 0
        let closing = abs(pet) * (s.phase == .reacting ? 1 : 0.73)
        p.eyelids = follow(p.eyelids, (1 - closing) * (1 - blink), 0.036)
        hair.advance(-p.tilt*54 - 1.3*p.lean + 1.8*sin(t*1.18), dt: dt, frequency: 11, damping: 0.48)
        hem.advance(-p.lean*0.84 + 2.5*sin(1.02*t), dt: dt, frequency: 7, damping: 0.61)
        p.hair = hair.x; p.skirt = hem.x
        pose = p
    }
}
