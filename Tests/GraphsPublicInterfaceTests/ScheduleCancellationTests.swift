#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct ScheduleCancellationTests {
        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test(arguments: [false, true])
        func cancellationStopsBeforeTheNextAgent(checkingConflicts: Bool) async {
            await Task {
                let vertices = [Vertex(), Vertex(), Vertex()]
                let graph = InlineGraph(vertices: vertices, edges: [])
                let count = vertices.count
                let trips = vertices.map { (from: $0, to: $0) }
                var plans = 0
                var laterHashes = 0

                // Each agent stays put. After the last plan begins, the first vertex
                // is next hashed when checking whether two agents occupy the same place.
                vertices[0].onHash = {
                    if !checkingConflicts || plans == count { withUnsafeCurrentTask { $0?.cancel() } }
                }
                vertices[1].onHash = {
                    if Task.isCancelled { laterHashes += 1 }
                }

                let finished: Void? = try? graph.withTaskCancellation { view in
                    let routes = view.agentSchedules(
                        for: trips,
                        using: .conflictBasedSearch(maximumSteps: 0).observing { _ in plans += 1 }
                    )
                    #expect(routes == nil)
                }
                #expect(finished == nil)
                #expect(plans == (checkingConflicts ? trips.count : 0))
                #expect(laterHashes == 0)
                #expect(graph.agentSchedules(for: trips, using: .conflictBasedSearch(maximumSteps: 0)) == vertices.map { [$0] })
            }.value
        }
    }
#endif
