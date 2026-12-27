#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct PaletteCancellationTests {
        private struct CancellingColor: IntegerBasedColor {
            let integerValue: Int

            init?(integerValue: Int) {
                self.integerValue = integerValue
                if integerValue == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        @Test func greedyDoesNotStoreAColorThatCancelledDuringConstruction() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1)])
                var colors = DictionaryPropertyMap<Int, CancellingColor?>(defaultValue: nil)
                let summary = try? graph.withTaskCancellation { view in
                    view.coloring(storingIn: &colors, using: GreedyColoring())
                }
                #expect(summary == nil)
                #expect(colors[0]?.integerValue == 0)
                #expect(colors[1] == nil)

                let ordinary = graph.coloring(storingIn: &colors, using: GreedyColoring())
                #expect(ordinary.isProper && ordinary.colorCount == 2)
                #expect(colors[1]?.integerValue == 1)
            }.value
        }

        private struct CancellingComparison: IntegerBasedColor {
            let integerValue: Int

            init?(integerValue: Int) {
                self.integerValue = integerValue
                if Task.isCancelled { Issue.record("Requested another color after cancellation") }
            }

            static func == (lhs: Self, rhs: Self) -> Bool {
                withUnsafeCurrentTask { $0?.cancel() }
                return lhs.integerValue == rhs.integerValue
            }
        }

        @Test(arguments: [false, true])
        func comparingAnUnavailableColorStopsThePaletteSearch(useDSatur: Bool) async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1)])
                var colors = DictionaryPropertyMap<Int, CancellingComparison?>(defaultValue: nil)
                let summary = try? graph.withTaskCancellation { view in
                    if useDSatur {
                        return view.coloring(storingIn: &colors, using: DSatur())
                    }
                    return view.coloring(storingIn: &colors, using: GreedyColoring())
                }
                #expect(summary == nil)
                #expect(graph.vertices().compactMap { colors[$0]?.integerValue } == [0])
            }.value
        }
    }
#endif
