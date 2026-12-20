#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Foundation
    import Graphs
    import Testing

    struct HierarchyCompletionTests {
        private typealias Network = WeightedGraph<Int, UInt>
        private typealias Index = ContractionHierarchy<CancellableGraphView<Network>, UInt>
        private typealias Snapshot = ContractionHierarchySnapshot<Int, UInt>

        private func network() -> Network {
            Network {
                (0, 2, 9)
                (0, 1, 1)
                (1, 2, 1)
            }
        }

        @MainActor
        @Test(arguments: [false, true])
        func interruptedIndexesStayUnavailableInLaterTasks(restoring: Bool) async throws {
            let graph = network()
            let saved = graph.contractionHierarchy(weight: .value, vertexRank: { $0 == 1 ? 0 : 1 }).snapshot()
            var interrupted: Index?
            try await Task { @MainActor in
                let view = try graph.withTaskCancellation { $0 }
                if restoring {
                    interrupted = Index.restore(
                        from: saved,
                        graph: view,
                        weight: .init { edge, input in
                            withUnsafeCurrentTask { $0?.cancel() }
                            return input.base[edge]
                        }
                    )
                } else {
                    interrupted = view.contractionHierarchy(
                        weight: .uniform(UInt(1)),
                        vertexRank: { vertex in
                            withUnsafeCurrentTask { $0?.cancel() }
                            return vertex
                        }
                    )
                }
                #expect(Task.isCancelled)
            }.value

            #expect(!Task.isCancelled)
            let index = try #require(interrupted)
            #expect(index.shortestDistance(from: 0, to: 0) == nil)
            #expect(index.shortestPath(from: 0, to: 0) == nil)
            #expect(index.shortestDistance(from: 0, to: 2) == nil)
            #expect(index.shortestPath(from: 0, to: 2) == nil)

            let snapshot = index.snapshot()
            #expect(snapshot.vertexLevels.isEmpty)
            #expect(snapshot.shortcuts.isEmpty)
            let decoded = try JSONDecoder().decode(Snapshot.self, from: JSONEncoder().encode(snapshot))
            let rebuilt = ContractionHierarchy.restore(from: decoded, graph: graph, weight: .value)
            #expect(rebuilt.shortestDistance(from: 0, to: 2) == 2)
            #expect(rebuilt.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
        }

        @MainActor
        @Test func cancelledQueryLeavesACompletedIndexReusable() async throws {
            let graph = network()
            let view = try graph.withTaskCancellation { $0 }
            let index = view.contractionHierarchy(weight: .init { edge, input in input.base[edge] })
            await Task { @MainActor in
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(index.shortestDistance(from: 0, to: 2) == nil)
            }.value
            #expect(index.shortestDistance(from: 0, to: 2) == 2)
            #expect(index.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
            #expect(index.snapshot().vertexLevels.count == 3)
        }

        @Test(arguments: [
            #"{"version":3,"vertexLevels":[{"vertex":0,"level":0}],"shortcuts":[]}"#,
            #"{"version":3,"vertexLevels":[{"vertex":0,"level":0},{"vertex":3,"level":1},{"vertex":4,"level":2}],"shortcuts":[]}"#,
        ])
        func incompleteCurrentSnapshotRebuildsFromOneCapture(json: String) throws {
            let saved = try JSONDecoder().decode(Snapshot.self, from: Data(json.utf8))
            let graph = network()
            var reads = 0
            let rebuilt = ContractionHierarchy.restore(
                from: saved,
                graph: graph,
                weight: .init { edge, input in
                    reads += 1
                    return input[edge]
                }
            )
            #expect(reads == 3)
            #expect(rebuilt.shortestDistance(from: 0, to: 2) == 2)
            #expect(rebuilt.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
            #expect(rebuilt.snapshot().vertexLevels.count == 3)
        }

        @Test(arguments: [
            [0, 0, 1], [1, 0, 3], [1, -1, 2], [1, 0, 2, 0],
        ])
        func restoredLevelsMustFormAPermutation(levels: [Int]) throws {
            let entries = levels.enumerated().map { ["vertex": $0.offset % 3, "level": $0.element] }
            let json: [String: Any] = ["version": 3, "vertexLevels": entries, "shortcuts": []]
            let saved = try JSONDecoder().decode(Snapshot.self, from: JSONSerialization.data(withJSONObject: json))
            let index = ContractionHierarchy.restore(from: saved, graph: network(), weight: .value)
            #expect(index.snapshot().vertexLevels.map(\.level).sorted() == [0, 1, 2])
            #expect(index.shortestDistance(from: 0, to: 2) == 2)
            #expect(index.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
        }

        @Test(arguments: [0, 2, 3, 4, 5])
        func invalidShortcutRebuildsFromCapturedArcs(via: Int) throws {
            // 0 and 2 are the endpoints. 3 has only a reversed first half.
            // 4 is contracted after the endpoints and 5 is absent.
            let graph = Network {
                (0, 2, 9)
                (0, 1, 1)
                (1, 2, 1)
                (3, 0, 1)
                (3, 2, 1)
                (0, 4, 3)
                (4, 2, 3)
            }
            let levels = [1, 3, 0, 2, 4].enumerated().map { ["vertex": $0.element, "level": $0.offset] }
            let shortcut = ["source": 0, "target": 2, "via": via, "weight": 1]
            let json: [String: Any] = ["version": 3, "vertexLevels": levels, "shortcuts": [shortcut]]
            let saved = try JSONDecoder().decode(Snapshot.self, from: JSONSerialization.data(withJSONObject: json))
            var reads = 0
            let index = ContractionHierarchy.restore(
                from: saved,
                graph: graph,
                weight: .init { edge, input in
                    reads += 1
                    return input[edge]
                }
            )
            #expect(reads == 7)
            #expect(index.shortestDistance(from: 0, to: 2) == 2)
            // An endpoint used as its own intermediate can expand forever.
            try #require(!index.snapshot().shortcuts.contains { $0.via == via && $0.source == 0 && $0.target == 2 })
            #expect(index.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
        }

        @Test func negativeShortcutCostForcesRebuild() throws {
            let data = Data(
                """
                {"version":3,"vertexLevels":[{"vertex":1,"level":0},{"vertex":0,"level":1},{"vertex":2,"level":2}],
                 "shortcuts":[{"source":0,"target":2,"via":1,"weight":-1}]}
                """.utf8
            )
            let saved = try JSONDecoder().decode(ContractionHierarchySnapshot<Int, Int>.self, from: data)
            let index = ContractionHierarchy.restore(from: saved, graph: network(), weight: .nonnegative(.uniform(1)))
            #expect(index.shortestDistance(from: 0, to: 2) == 1)
            #expect(index.shortestPath(from: 0, to: 2)?.vertices == [0, 2])
        }
    }
#endif
