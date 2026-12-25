// Checks the four-finger tap recognizer with made-up trackpad frames:
//   swiftc Sources/FourFingerTap.swift tools/check_tap.swift -o build/check_tap && build/check_tap
@main struct CheckTap {
    static func fingers(_ n: Int32, x: Float = 0) -> [Touch] {
        (0..<n).map { Touch(id: $0, x: 0.2 + Float($0) * 0.1 + x, y: 0.5) }
    }

    static func main() {
        func taps(_ frames: [([Touch], Double)]) -> Int {
            var tap = FourFingerTap()
            return frames.filter { tap.feed($0.0, at: $0.1) }.count
        }
        func expect(_ name: String, _ got: Int, _ want: Int) {
            precondition(got == want, "\(name): got \(got), want \(want)")
        }
        let staggered = [(fingers(2), 0.0), (fingers(4), 0.03), (fingers(4, x: 0.01), 0.1), (fingers(1), 0.14), ([], 0.16)]
        expect("staggered tap", taps(staggered), 1)
        expect("two taps in a row", taps(staggered + staggered.map { ($0.0, $0.1 + 1) }), 2)
        expect("three fingers", taps([(fingers(3), 0), ([], 0.1)]), 0)
        expect("five fingers", taps([(fingers(4), 0), (fingers(5), 0.05), (fingers(4), 0.1), ([], 0.15)]), 0)
        expect("quick swipe", taps([(fingers(4), 0), (fingers(4, x: 0.1), 0.1), ([], 0.15)]), 0)
        expect("long hold", taps([(fingers(4), 0), (fingers(4), 0.4), ([], 0.5)]), 0)
        expect("no touch", taps([([], 0), ([], 1)]), 0)
        print("four-finger tap: all checks passed")
    }
}
