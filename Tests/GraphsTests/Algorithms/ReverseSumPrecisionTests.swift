#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Testing

    @testable import Graphs

    struct ReverseSumPrecisionTests {
        @Test func spacingAtAndBeyondTheSmallestBit() {
            func check<T: BinaryFloatingPoint>(_: T.Type) {
                for small in [T.leastNonzeroMagnitude, 1, 0.25] {
                    // The spacing at this power of two equals small. At twice
                    // this value it is too large to represent every increment.
                    let boundary = small / T.ulpOfOne
                    var largeFirst = ReverseSumPrecision()
                    largeFirst.record(boundary * 2, total: .finite(boundary * 2))
                    #expect(!largeFirst.requiresForward)
                    largeFirst.record(small, total: .finite(small))
                    #expect(largeFirst.requiresForward)

                    for smallFirst in [false, true] {
                        var precision = ReverseSumPrecision()
                        let first = smallFirst ? small : boundary
                        let second = smallFirst ? boundary : small
                        precision.record(first, total: .finite(first))
                        precision.record(second, total: .finite(boundary + small))
                        #expect(!precision.requiresForward)
                        precision.record(boundary, total: .finite(boundary * 2))
                        #expect(precision.requiresForward)
                        precision.record(T.zero, total: .finite(.zero))
                        #expect(precision.requiresForward)
                    }
                }
            }

            check(Float.self)
            check(Double.self)
        }

        @Test func nonfiniteTotalsRequireForwardSearch() {
            func check<T: BinaryFloatingPoint>(_: T.Type) {
                for total in [Cost<T>.infinite, .finite(.infinity), .finite(.nan)] {
                    var precision = ReverseSumPrecision()
                    precision.record(T.greatestFiniteMagnitude, total: total)
                    #expect(precision.requiresForward)
                }
            }

            check(Float.self)
            check(Double.self)
        }
    }
#endif
