/// SplitMix64. Draws and permutations depend only on this algorithm and the run seed.
package struct Generator: RandomNumberGenerator {
    private var state: UInt64

    package init(state: UInt64) { self.state = state }

    package mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }

    package mutating func draw(_ range: ClosedRange<Int>) -> Int {
        let lower = UInt(bitPattern: range.lowerBound)
        let count = UInt(bitPattern: range.upperBound) &- lower &+ 1
        let bits = UInt(truncatingIfNeeded: next())
        return Int(bitPattern: lower &+ (count == 0 ? bits : bits % count))
    }

}

func fingerprint(_ bytes: some Sequence<UInt8>) -> UInt64 {
    bytes.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
}
