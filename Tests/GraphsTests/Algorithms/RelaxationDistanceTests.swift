import Testing

@testable import Graphs

struct RelaxationDistanceTests {
    /// An exact number in two parts, each worth half the bits of a weight. A `Double` would round 64-bit weights.
    private struct Halves: Equatable {
        let high: Int
        let low: Int

        init(high: Int, low: Int, bits: Int) {
            self.high = high + low >> bits
            self.low = low & (1 << bits - 1)
        }

        init<Weight: FixedWidthInteger>(_ distance: RelaxationDistance<Weight>) {
            let bits = Weight.bitWidth / 2
            self.init(high: distance.wraps << bits + Int(distance.value >> bits), low: Int(distance.value & (1 << bits - 1)), bits: bits)
        }
    }

    /// Compares sums and differences with the exact result, which the weight type cannot always hold.
    private func expectExactArithmetic<Weight: FixedWidthInteger>(_ type: Weight.Type) {
        let bits = Weight.bitWidth / 2
        let samples: [Weight] = [.min, .min / 2, 0, 1, 3, .max / 2, .max]
        for first in samples {
            for second in samples {
                let (lhs, rhs) = (RelaxationDistance(first), RelaxationDistance(second))
                let (left, right) = (Halves(lhs), Halves(rhs))
                #expect(Halves(lhs + rhs) == Halves(high: left.high + right.high, low: left.low + right.low, bits: bits), "\(first) + \(second) as \(type)")
                #expect(Halves(lhs - rhs) == Halves(high: left.high - right.high, low: left.low - right.low, bits: bits), "\(first) - \(second) as \(type)")
                #expect(lhs + rhs - rhs == lhs)
                #expect((lhs < rhs) == (first < second))
            }
        }
        // Many wraps add up.
        let sum = (0 ..< 1_000).reduce(RelaxationDistance<Weight>.zero) { total, _ in total + RelaxationDistance(.max) }
        #expect(sum > RelaxationDistance(.max))
        #expect((0 ..< 1_000).reduce(sum) { total, _ in total - RelaxationDistance(.max) } == .zero)
    }

    @Test func integersOfEveryWidthKeepTheirWraps() {
        expectExactArithmetic(Int.self)
        expectExactArithmetic(UInt.self)
        expectExactArithmetic(Int64.self)
        expectExactArithmetic(UInt64.self)
        expectExactArithmetic(Int32.self)
        expectExactArithmetic(UInt32.self)
        expectExactArithmetic(Int16.self)
        expectExactArithmetic(UInt16.self)
        expectExactArithmetic(Int8.self)
        expectExactArithmetic(UInt8.self)
    }

    @Test func otherNumbersAddDirectly() {
        #expect((RelaxationDistance(0.5) + RelaxationDistance(.infinity)).value == .infinity)
        #expect((RelaxationDistance(Float(2.5)) - RelaxationDistance(1)).value == 1.5)
        #expect((RelaxationDistance(Fraction(halves: 3)) + RelaxationDistance(Fraction(halves: 4))).value == Fraction(halves: 7))
        #expect((RelaxationDistance(Fraction(halves: 3)) - RelaxationDistance(Fraction(halves: 4))).value == Fraction(halves: -1))
    }

    /// A number that is neither an integer nor a floating-point type.
    private struct Fraction: AdditiveArithmetic, Comparable {
        var halves: Int
        static let zero = Fraction(halves: 0)
        static func + (lhs: Self, rhs: Self) -> Self { Fraction(halves: lhs.halves + rhs.halves) }
        static func - (lhs: Self, rhs: Self) -> Self { Fraction(halves: lhs.halves - rhs.halves) }
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.halves < rhs.halves }
    }
}
