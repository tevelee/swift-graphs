#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowDescriptorCancellationTests {
        private final class Key: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        // Two occurrences of one edge force updates to aggregate by descriptor.
        private struct Network: VertexListGraph, EdgeListGraph, IncidenceGraph {
            let start = Key()
            let end = Key()
            let isolated = Key()
            let edge = Key()
            var stop: Read?
            var parallel: [Key] = []

            var vertexCount: Int { 3 }
            var edgeCount: Int { 2 + parallel.count }
            func vertices() -> [Key] { [start, end, isolated] }
            func edges() -> [Key] { [edge, edge] + parallel }
            func outgoingEdges(of vertex: Key) -> [Key] { vertex === start ? edges() : [] }
            func source(of edge: Key) -> Key? {
                if stop == .source { FlowDescriptorCancellationTests.cancel() }
                return start
            }
            func destination(of edge: Key) -> Key? {
                if stop == .destination { FlowDescriptorCancellationTests.cancel() }
                return end
            }
        }

        private static func cancel() { withUnsafeCurrentTask { $0?.cancel() } }

        enum Read: CaseIterable, Sendable {
            case source, destination, unitCost
        }

        @Test(arguments: Read.allCases)
        func interruptedReadDoesNotHashTheReturnedDescriptor(_ stop: Read) async {
            await Task {
                let input = Network(stop: stop)
                var lateHashes = 0
                for key in [input.start, input.end, input.edge] {
                    key.onHash = { if Task.isCancelled { lateHashes += 1 } }
                }
                let result = try? input.withTaskCancellation { graph in
                    graph.minimumCostFlow(
                        from: input.start,
                        to: input.end,
                        capacity: .uniform(1),
                        unitCost: .edge { _ in
                            if stop == .unitCost { Self.cancel() }
                            return 1
                        }
                    )
                }
                #expect(result == nil)
                #expect(lateHashes == 0)
            }.value
        }

        // Derive the number of hash calls from a control, including the last cut insertion.
        private static func checkVertexHashes(stop: Int?) -> Int {
            let input = Network()
            var hashes = 0
            for vertex in input.vertices() {
                vertex.onHash = {
                    hashes += 1
                    if hashes == stop { Self.cancel() }
                }
            }
            let result = try? input.withTaskCancellation { graph in
                let flow = graph.maximumFlow(from: input.start, to: input.end, using: .dinic(capacity: .uniform(1)))
                if Task.isCancelled {
                    #expect(flow.flowValue == 0 && flow.edgeFlows.isEmpty && flow.residualCapacities.isEmpty)
                    #expect(flow.minCutEdges.isEmpty && flow.sourceSideVertices.isEmpty && flow.sinkSideVertices.isEmpty)
                }
                return flow.flowValue
            }
            if let stop {
                #expect(result == nil)
                #expect(hashes == stop)
            } else {
                #expect(result == 2)
            }
            return hashes
        }

        @Test func cancellationAtAnyVertexHashDiscardsTheFlowAndCut() async throws {
            let count = Self.checkVertexHashes(stop: nil)
            try #require(count > 0)
            for stop in 1 ... count {
                await Task { _ = Self.checkVertexHashes(stop: stop) }.value
            }
        }

        enum Method: CaseIterable, Sendable {
            case fordFulkerson, edmondsKarp, successiveShortestPaths
        }

        private static func checkEdgeHashes(_ method: Method, stop: Int?) -> Int {
            let input = Network(parallel: [Key(), Key()])
            var hashes = 0
            var eventsAfterCancellation = 0
            for edge in input.edges() {
                edge.onHash = {
                    hashes += 1
                    if hashes == stop { Self.cancel() }
                }
            }
            func observe() {
                if Task.isCancelled { eventsAfterCancellation += 1 }
            }
            let result = try? input.withTaskCancellation { graph in
                let s = input.start
                let t = input.end
                switch method {
                    case .fordFulkerson:
                        return graph.maximumFlow(from: s, to: t, using: .fordFulkerson(capacity: .uniform(1)).observing { _ in observe() }).flowValue
                    case .edmondsKarp:
                        return graph.maximumFlow(from: s, to: t, using: .edmondsKarp(capacity: .uniform(1)).observing { _ in observe() }).flowValue
                    case .successiveShortestPaths:
                        return graph.minimumCostFlow(
                            from: s,
                            to: t,
                            using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .uniform(1)).observing { _ in observe() }
                        ).flowValue
                }
            }
            if let stop {
                #expect(result == nil)
                #expect(hashes == stop)
                #expect(eventsAfterCancellation == 0)
            } else {
                #expect(result == input.edgeCount)
            }
            return hashes
        }

        @Test(arguments: Method.allCases)
        func interruptedFlowRecordEmitsNoUpdate(_ method: Method) async throws {
            let count = Self.checkEdgeHashes(method, stop: nil)
            try #require(count > 0)
            for stop in 1 ... count {
                await Task { _ = Self.checkEdgeHashes(method, stop: stop) }.value
            }
        }
    }
#endif
