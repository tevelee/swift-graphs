#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct BlossomCancellationTests {
        private final class Probe {
            var armed = false
            var hashes = 0
            var lateHashes = 0
            let stop: Int?

            init(stop: Int?) { self.stop = stop }

            func read() {
                guard armed else { return }
                if Task.isCancelled {
                    lateHashes += 1
                } else {
                    hashes += 1
                    if hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
        }

        private struct Vertex: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                probe.read()
                hasher.combine(id)
            }
        }

        @Test func aCancelledVertexIndexDoesNotReadAnotherKey() async throws {
            try await Task {
                let probe = Probe(stop: 1)
                let keys = (0 ..< 64).map { Vertex(id: $0, probe: probe) }
                let graph = InlineGraph(vertices: keys, edges: [(keys[1], keys[0])])
                let checked = try graph.withTaskCancellation { $0 }
                probe.armed = true
                let result = checked.maximumMatching(using: .blossom())
                #expect(Task.isCancelled)
                #expect(probe.lateHashes == 0)
                #expect(result.matchingSize == 0)
                #expect(result.unmatchedVertices.isEmpty)
            }.value
        }

        @Test func anInterruptedAugmentationSkipsThePartnerIndex() async throws {
            // The one selected edge leaves 62 isolates. After augmentation the only
            // remaining descriptor work is recording partners and unmatched vertices.
            func solve(stop: Int?) throws -> Int {
                let probe = Probe(stop: stop)
                let keys = (0 ..< 64).map { Vertex(id: $0, probe: probe) }
                let graph = InlineGraph(vertices: keys, edges: [(keys[1], keys[0])])
                let checked = try graph.withTaskCancellation { $0 }
                let result = checked.maximumMatching(
                    using: .blossom().observing { event in
                        if case .matchingAugmented = event {
                            probe.armed = true
                            if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                )
                probe.armed = false
                #expect(probe.lateHashes == 0)
                if stop == nil {
                    #expect(result.matchingEdges == [SimpleEdge(source: keys[1], destination: keys[0])])
                    #expect(result[keys[0]] == keys[1] && result[keys[1]] == keys[0])
                    #expect(result.unmatchedVertices == Set(keys.dropFirst(2)))
                } else {
                    #expect(Task.isCancelled)
                    #expect(result.matchingSize == 0)
                    #expect(result.unmatchedVertices.isEmpty)
                }
                return probe.hashes
            }

            let hashes = try solve(stop: nil)
            #expect(hashes > 0)
            for stop in 0 ... hashes {
                try await Task { _ = try solve(stop: stop) }.value
            }
        }
    }
#endif
