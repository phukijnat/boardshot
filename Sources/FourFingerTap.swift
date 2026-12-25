/// One finger in one trackpad frame. Position is 0...1 across the trackpad.
struct Touch {
    var id: Int32
    var x: Float
    var y: Float
}

/// Recognizes a four-finger tap from trackpad frames: exactly four fingers
/// at most, down and up quickly, without sliding (that's a macOS swipe or pinch).
struct FourFingerTap {
    private static let maxDuration = 0.3   // seconds, first finger down to last finger up
    private static let maxTravel: Float = 0.05

    private var began: Double?
    private var peak = 0
    private var slid = false
    private var origins: [Int32: Touch] = [:]

    /// Feed every frame, with only the fingers touching the surface. True when a tap just ended.
    mutating func feed(_ touches: [Touch], at time: Double) -> Bool {
        if touches.isEmpty {
            defer { self = FourFingerTap() }
            guard let began else { return false }
            return peak == 4 && !slid && time - began <= Self.maxDuration
        }
        if began == nil { began = time }
        peak = max(peak, touches.count)
        for t in touches {
            let o = origins[t.id] ?? t
            origins[t.id] = o
            if abs(t.x - o.x) > Self.maxTravel || abs(t.y - o.y) > Self.maxTravel { slid = true }
        }
        return false
    }
}
