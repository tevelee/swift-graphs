#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    struct AllPairsRepairTests {
        private typealias Table = AllPairsShortestPaths<String, String, Double>

        @Test func travelOrderRetainsOriginalEdgesAndUnreachableEntries() throws {
            let prefix = Double(1 << 53)
            let arcs: [Table.CapturedArc] = [
                (2, ("last", 1), 3),
                (1, ("middle", 1), 2),
                (0, ("direct", prefix + 2), 3),
                (0, ("costly", prefix + 4), 1),
                (0, ("first", prefix), 1),
                (0, ("tie", prefix), 1),
            ]
            var emitted: [Cost<Double>] = []
            let row = try #require(
                Table.recomputedRow(
                    from: 0,
                    vertices: ["s", "a", "b", "t", "isolate"],
                    along: arcs,
                    cancellation: .init(enabled: false),
                    emit: { _, cost in emitted.append(cost) }
                )
            )
            #expect(emitted == [.finite(0), .finite(prefix), .finite(prefix), .finite(prefix), .infinite])
            #expect(row.distances["t"] == .finite(prefix))
            #expect(row.distances["isolate"] == .infinite)
            #expect(row.predecessors == ["a": "first", "b": "middle", "t": "last"])
        }

        @Test func roundedImprovementCannotReplaceAPathWithACycle() throws {
            let prefix = Double(1 << 53)
            let arcs: [Table.CapturedArc] = [
                (0, ("first", prefix), 1),
                (1, ("out", 1), 2),
                (2, ("back", -0.75), 1),
                (1, ("last", 0), 3),
            ]
            let row = try #require(
                Table.recomputedRow(from: 0, vertices: ["s", "a", "b", "t"], along: arcs, cancellation: .init(enabled: false))
            )
            #expect(row.predecessors == ["a": "first", "b": "out", "t": "last"])
            for vertex in ["a", "b", "t"] {
                #expect(row.distances[vertex] == .finite(prefix))
            }
        }

        @Test func onlyReachableNegativeCyclesRejectARow() {
            let arcs: [Table.CapturedArc] = [(1, ("loop", -1), 1)]
            var cycles = 0
            var entries = 0
            for source in 0 ..< 2 {
                let row = Table.recomputedRow(
                    from: source,
                    vertices: ["s", "t"],
                    along: arcs,
                    cancellation: .init(enabled: false),
                    negativeCycle: { cycles += 1 },
                    emit: { _, _ in entries += 1 }
                )
                #expect((row == nil) == (source == 1))
            }
            #expect(cycles == 1)
            #expect(entries == 2)
        }

        @Test(arguments: [0, 1])
        func cancellationDuringPublicationDiscardsEarlierRows(stop: Int) async {
            await Task {
                let vertices = ["s", "t"]
                var entries: [Int] = []
                let table = Table(vertices: vertices, cancellation: .init(enabled: true)) { source, _ in
                    Table.recomputedRow(
                        from: source,
                        vertices: vertices,
                        along: [],
                        cancellation: .init(enabled: true),
                        emit: { index, _ in
                            if source == 1 {
                                entries.append(index)
                                if index == stop { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                    )
                }
                #expect(entries == Array(0 ... stop))
                #expect(table.distances.isEmpty)
                #expect(table.predecessors.isEmpty)
            }.value
        }
    }
#endif
