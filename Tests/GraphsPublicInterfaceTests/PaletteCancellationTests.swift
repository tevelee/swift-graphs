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

        private struct Slot: IntegerBasedColor {
            let integerValue: Int

            init?(integerValue: Int) {
                self.integerValue = integerValue
            }

            func hash(into hasher: inout Hasher) {
                if Task.isCancelled { Issue.record("Hashed the slot returned by a cancelled read") }
                hasher.combine(integerValue)
            }

            static func == (lhs: Self, rhs: Self) -> Bool {
                if Task.isCancelled { Issue.record("Compared the slot returned by a cancelled read") }
                return lhs.integerValue == rhs.integerValue
            }
        }

        private struct Slots: MutablePropertyMap {
            var values: [Int: Slot] = [:]

            subscript(vertex: Int) -> Slot? {
                get {
                    let slot = values[vertex]
                    if slot != nil { withUnsafeCurrentTask { $0?.cancel() } }
                    return slot
                }
                set { values[vertex] = newValue }
            }
        }

        @Test(arguments: [false, true])
        func discardInterruptedNeighborColor(sequential: Bool) async {
            await Task {
                let conflicts = InlineGraph(edges: [(0, 1)])
                var slots = Slots()
                let result = try? conflicts.withTaskCancellation { graph in
                    if sequential {
                        return graph.coloring(storingIn: &slots, using: SequentialColoring(using: .sorted(by: <)))
                    }
                    return graph.coloring(storingIn: &slots)
                }
                #expect(result == nil)
                #expect(slots.values.count == 1)
            }.value
        }

        @Test func discardInterruptedLoopColor() async {
            await Task {
                let conflicts = WeightedGraph<Int, Int> { (0, 0, 1) }
                var slots = Slots()
                let result = try? conflicts.withTaskCancellation { graph in
                    graph.coloring(storingIn: &slots)
                }
                #expect(result == nil)
                #expect(slots.values[0]?.integerValue == 0)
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
