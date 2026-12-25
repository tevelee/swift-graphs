#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct AStarQueueCancellationTests {
        enum Stop: CaseIterable {
            case insertionHash, removalComparison, lookupHash
        }

        private final class Probe {
            var armed: Stop?
            var interrupted: Stop?
            var workAfterStop: [String] = []

            func cancel(at step: Stop) {
                interrupted = step
                armed = nil
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }

        private struct Vertex: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                if probe.interrupted == .removalComparison { probe.workAfterStop.append("vertex hash") }
                if let stop = probe.armed, stop != .removalComparison { probe.cancel(at: stop) }
                hasher.combine(id)
            }
        }

        private struct Priority: Comparable {
            let value: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool {
                if lhs.probe.interrupted == .lookupHash { lhs.probe.workAfterStop.append("priority equality") }
                return lhs.value == rhs.value
            }

            static func < (lhs: Self, rhs: Self) -> Bool {
                if lhs.probe.interrupted == .insertionHash { lhs.probe.workAfterStop.append("heap insertion") }
                if lhs.probe.armed == .removalComparison { lhs.probe.cancel(at: .removalComparison) }
                return lhs.value < rhs.value
            }
        }

        @Test(arguments: Stop.allCases)
        func interruptedQueueOperationDoesNotStartTheNextStep(stop: Stop) async {
            await Task {
                let probe = Probe()
                let vertices = (0 ... 8).map { Vertex(id: $0, probe: probe) }
                let input = InlineGraph(edges: vertices.dropFirst().map { (vertices[0], $0) })
                let completed = try? input.withTaskCancellation { graph in
                    let search = AStarVisits(
                        on: graph,
                        from: vertices[0],
                        edgeWeight: .uniform(UInt(1)),
                        heuristic: .init { vertex, _ in vertex.id },
                        calculateTotalCost: { _, id in
                            // The second child has a sibling already in the heap.
                            if stop == .insertionHash && id == 2 { probe.armed = stop }
                            return Priority(value: id, probe: probe)
                        }
                    )
                    var iterator = search.makeIterator()
                    if stop == .removalComparison {
                        // Finish the root so removing the minimum reorders the heap.
                        #expect(iterator.next()?.currentVertex.id == 0)
                    }
                    if stop != .insertionHash { probe.armed = stop }
                    #expect(iterator.next() == nil)
                    #expect(iterator.next() == nil)
                    return true
                }
                #expect(completed == nil)
                #expect(probe.interrupted == stop)
                #expect(probe.workAfterStop.isEmpty)
            }.value
        }
    }
#endif
