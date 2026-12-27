import Foundation

struct Actor: Decodable {
    struct Persona: Decodable { let sensitivity, tilt: Double }
    struct Rig: Decodable { let hair, fabric, accent: String; let headRadius: Double }
    let version: Int
    let characterId, name, outfitId: String
    let personality: Persona
    let rig: Rig
    let capabilities: Set<String>
    let fallbacks: [String: String]

    func resolve(_ intent: String) -> String {
        if capabilities.contains(intent) { return intent }
        if let alt = fallbacks[intent], capabilities.contains(alt) { return alt }
        return "rest"
    }

    static func read(_ url: URL) throws -> [Actor] {
        let entries = try JSONDecoder().decode([Actor].self, from: Data(contentsOf: url))
        guard !entries.isEmpty, Set(entries.map(\.characterId)).count == entries.count,
              entries.allSatisfy({ $0.version == 1 && (0...1).contains($0.personality.sensitivity)
                && (0...2).contains($0.personality.tilt) && (15...55).contains($0.rig.headRadius)
                && $0.capabilities.contains("read") }) else { throw CocoaError(.fileReadCorruptFile) }
        return entries
    }
}

enum Job: String, CaseIterable {
    case reading, completed, approval, cancelled
    var title: String {
        switch self {
        case .reading: return "继续阅读"
        case .completed: return "中途完成"
        case .approval: return "等待确认"
        case .cancelled: return "中途取消"
        }
    }
}

enum Touch: String { case poke, glance, guardHand, stroke, nuzzle }
enum Phase: String { case reading, reacting, lingering, blending, reporting, waiting, resting }

/// A single interaction owns the body. No animation callback can write to the job.
struct Beat {
    let touch: Touch
    let started, end: Double
    let bookOpen: Bool
    static let hold = 2.5, blend = 0.36
    var release: Double { end + Self.hold }
    var done: Double { release + Self.blend }
}

struct Scene {
    let actor: Actor
    private(set) var now = 0.0, page = 0.0, alert = 0.0, comfort = 0.0
    private(set) var job = Job.reading, beat: Beat?
    private(set) var hearts = 0, pokes = 0
    private var lastPoke = -Double.infinity, burstStart = -Double.infinity
    private var nextNuzzle = false, contactStart = 0.0

    init(_ actor: Actor) { self.actor = actor }

    var approvalVisible: Bool { job == .approval }
    var phase: Phase {
        if let b = beat {
            if now < b.end { return .reacting }
            if now < b.release { return .lingering }
            if now < b.done { return .blending }
        }
        switch job {
        case .reading: return .reading
        case .completed: return .reporting
        case .approval: return .waiting
        case .cancelled: return .resting
        }
    }

    mutating func advance(to time: Double) {
        guard time >= now, time.isFinite else { return }
        let elapsed = time - now
        alert *= exp(-elapsed / 6.0)
        comfort *= exp(-elapsed / 9.0)
        if job == .reading { page += max(0, time - max(now, beat?.done ?? now)) }
        now = time
        if let b = beat, time >= b.done { beat = nil }
        if time - lastPoke >= 3 { pokes = 0 }
    }

    mutating func heartbeat() {
        if job == .reading { hearts += 1 }
    }
    mutating func receive(_ new: Job) {
        // A terminal result is immutable. Explicit replay creates a fresh scene.
        guard job == .reading || job == .approval else { return }
        if new != .reading || job == .approval { job = new }
    }
    mutating func clearMood() {
        alert = 0; comfort = 0; pokes = 0; lastPoke = -.infinity
    }
    mutating func poke() {
        let newBurst = now - lastPoke >= 3
        if newBurst { burstStart = now; pokes = 0 }
        lastPoke = now
        pokes = min(3, pokes + 1)
        alert = min(1, alert + actor.personality.sensitivity)
        comfort *= 0.6
        let touch: Touch = pokes == 3 && actor.resolve("guard") == "guard"
            ? .guardHand : (pokes > 1 || alert > 0.56 ? .glance : .poke)
        // Repeated taps update mood, never enqueue or restart the same beat.
        guard now - burstStart <= 3, newBurst || beat?.touch != touch else { return }
        perform(touch, duration: 1.05)
    }
    mutating func stroke() {
        alert *= 0.18; comfort = min(1, comfort + 0.65); pokes = 0; lastPoke = -.infinity
        if let b = beat, (b.touch == .stroke || b.touch == .nuzzle), now < b.end { return }
        perform(nextNuzzle ? .nuzzle : .stroke, duration: 1.25)
        nextNuzzle.toggle()
    }
    private mutating func perform(_ touch: Touch, duration: Double) {
        if beat == nil { contactStart = now }
        // Alternating gestures may blend, but must release the body for task results.
        guard now - contactStart <= 3.2 else { return }
        beat = Beat(touch: touch, started: now, end: now + duration,
                    bookOpen: beat?.bookOpen ?? (job == .reading || job == .approval))
    }
}

/// Exactly one owner per press. Only short-lived deltas are kept in memory.
struct Gesture {
    enum Action: Equatable { case none, poke, stroke, drag }
    let start: CGPoint, time: Double, onHead: Bool
    private var last: CGPoint, travel = 0.0, extent = 0.0
    private(set) var owner = Action.none
    init(_ p: CGPoint, at time: Double, head: Bool) {
        start = p; last = p; self.time = time; onHead = head
    }
    mutating func move(_ p: CGPoint, at t: Double) -> Action {
        if owner == .drag { return .drag }
        guard owner == .none else { return .none }
        travel += abs(p.x - last.x); last = p
        extent = max(extent, hypot(p.x - start.x, p.y - start.y))
        if !onHead && extent >= 6 || onHead && (abs(p.y - start.y) > 16 || extent > 43) {
            owner = .drag
        } else if onHead && t - time >= 0.11 && travel >= 14 {
            owner = .stroke
        }
        return owner
    }
    mutating func finish(_ p: CGPoint, at t: Double) -> Action {
        guard owner == .none else { return .none }
        let result = move(p, at: t)
        if result != .none { return result }
        if extent < 6 && t - time <= 0.55 { owner = .poke }
        return owner
    }
}

/// Shared event tape used by the app, the offscreen recording and tests.
struct Playback {
    private(set) var scene: Scene
    private(set) var outcome: Job?
    private var nextSecond = 1
    init(_ actor: Actor, outcome: Job? = nil) { scene = Scene(actor); self.outcome = outcome }
    mutating func interrupt() { outcome = nil }
    mutating func poke() { interrupt(); scene.poke() }
    mutating func stroke() { interrupt(); scene.stroke() }
    mutating func job(_ state: Job) { interrupt(); scene.receive(state) }
    mutating func calm() { scene.clearMood() }

    mutating func advance(to time: Double) {
        guard time >= scene.now && time.isFinite else { return }
        if let result = outcome {
            for (t, event) in [(1.6, 0), (3.1, 1), (4.0, 2)] where scene.now < t && time >= t {
                advanceClock(to: t)
                switch event {
                case 0: scene.poke()
                case 1: scene.stroke()
                default: scene.receive(result); outcome = nil
                }
            }
        }
        advanceClock(to: time)
    }
    private mutating func advanceClock(to time: Double) {
        // Coalesce a clock jump into one current heartbeat, never replay a backlog.
        if time >= Double(nextSecond) {
            scene.heartbeat()
            nextSecond = Int(time.rounded(.down)) + 1
        }
        scene.advance(to: time)
    }
}
