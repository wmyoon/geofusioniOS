import Foundation

struct Mulberry32 {
    private(set) var state: UInt32

    init(seed: Int) {
        let clipped = seed & 0x7fff_ffff
        self.state = UInt32(clipped)
    }

    mutating func next() -> Double {
        state = state &+ 0x6D2B79F5
        var t = imul(state ^ (state >> 15), 1 | state)
        t ^= t &+ imul(t ^ (t >> 7), 61 | t)
        let output = t ^ (t >> 14)
        return Double(output) / 4_294_967_296.0
    }

    mutating func nextInt(upperBound: Int) -> Int {
        guard upperBound > 0 else { return 0 }
        return Int(next() * Double(upperBound))
    }

    mutating func shuffle<T>(_ values: inout [T]) {
        guard values.count > 1 else { return }
        for idx in stride(from: values.count - 1, through: 1, by: -1) {
            let swapIdx = nextInt(upperBound: idx + 1)
            if idx != swapIdx {
                values.swapAt(idx, swapIdx)
            }
        }
    }

    private func imul(_ a: UInt32, _ b: UInt32) -> UInt32 {
        UInt32(truncatingIfNeeded: UInt64(a) * UInt64(b))
    }
}
