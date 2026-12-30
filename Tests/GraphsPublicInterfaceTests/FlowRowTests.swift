#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct FlowRowTests {
        private class Pipes: UndirectedIncidenceGraph, VertexListGraph, EdgeValuedGraph {
            let exposesBothIncidences: Bool
            let towns = AnyIterator([0, 1, 2, 0].makeIterator())
            var rows: [Int] = []
            var reads: [Int] = []
            var onRead: () -> Void = {}

            init(paired: Bool = false) { exposesBothIncidences = paired }
            func vertices() -> AnyIterator<Int> { towns }
            var vertexCount: Int { 4 }

            // Two occurrences of the same pipe, one continuation and a loop.
            func row(_ v: Int) -> [Int] {
                exposesBothIncidences ? [[0, 0], [1, 1, 2, 4, 5], [3]][v] : [[0, 0], [2, 4], []][v]
            }
            func outgoingEdges(of v: Int) -> AnyIterator<Int> {
                rows.append(v)
                var values = row(v).makeIterator()
                return AnyIterator {
                    self.onRead()
                    return values.next()
                }
            }
            func outDegree(of v: Int) -> Int { row(v).count }
            func source(of edge: Int) -> Int? { [0, 1, 1, 2, 1, 1][edge] }
            func destination(of edge: Int) -> Int? { source(of: edge ^ 1) }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
            subscript(edge: Int) -> Int {
                reads.append(edge)
                return [2, 6, 9][edge / 2]
            }
        }

        private final class Listed: Pipes, EdgeListGraph {
            var listings = 0
            var edgeCount: Int { 4 }
            func edges() -> [Int] {
                listings += 1
                return [2, 4, 0, 0]
            }
        }

        @Test func oneRowPerTown() {
            let pipes = Pipes()
            let transfer = pipes.flow(from: 0, to: 2)
            #expect(pipes.rows.isEmpty)
            let result = transfer.maximum(using: .dinic())
            #expect(result.flowValue == 4)
            #expect(result.cutEdges == [0, 0])
            #expect(result.flow(through: 0) == 4)
            #expect(pipes.rows == [0, 1, 2])
            #expect(pipes.reads == [0, 0, 2, 4])
        }

        @Test func listedInputPreservesOrderThroughAGenericQuery() {
            func send<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ g: G) -> Int
            where G.VertexDescriptor == Int, G.EdgeDescriptor == Int, G.Payload == Int {
                g.flow(from: 0, to: 2).maximum(capacity: .value).flowValue
            }
            let pipes = Listed()
            #expect(send(pipes) == 4)
            #expect(pipes.rows.isEmpty)
            #expect(pipes.listings == 1)
            #expect(pipes.reads == [2, 4, 0, 0])
        }

        @Test func symmetryRequiresBothDirectionsOfEveryParallelPipe() {
            for mask in 0 ..< 64 {
                let pipes = Pipes(paired: true)
                func visible(_ edge: Int) -> Bool { mask & (1 << edge) != 0 }
                let filtered = pipes.filterEdges(where: visible)
                let paired = [0, 2, 4].allSatisfy { visible($0) == visible($0 + 1) }
                #expect(filtered.exposesBothIncidences == paired, "mask \(mask)")
                #expect(pipes.rows == [0, 1, 2])
            }
        }

        @Test(arguments: [1, 3])
        func filteredSinglePassVerticesKeepBothDirectedLoopOccurrences(hidden: Int) {
            let pipes = Pipes(paired: true)
            let directed = pipes.filterEdges { $0 != hidden }
            let result = directed.flow(from: 0, to: 2).maximum(capacity: .uniform(1))
            #expect(result.flowValue == 1)
            #expect(result.edgeFlows[4] == 0 && result.edgeFlows[5] == 0)
            #expect(result.residualCapacities[4] == 1 && result.residualCapacities[5] == 1)
            #expect(pipes.rows == [0, 1, 2])
        }

        @Test func reversedPipesAndLoop() {
            let pipes = Pipes(paired: true)
            let result = pipes.flow(from: 2, to: 0).minimumCost(capacity: .value, unitCost: .uniform(1), demand: 3)
            #expect(result.isFeasible)
            #expect(result.totalCost == 6)
            #expect(result.flow(through: 1) == 3)
            #expect(result.flow(through: 0) == 0)
            #expect(pipes.rows == [0, 1, 2])
            #expect(pipes.reads == [0, 0, 1, 1, 2, 4, 3])
        }

        @Test func unlistedTerminalHasNoRow() {
            let pipes = Pipes()
            var flows = DictionaryPropertyMap<Int, Int>(defaultValue: -1)
            let total = pipes.flow(from: 0, to: 9).maximum(storingEdgeFlowsIn: &flows, using: .fordFulkerson())
            #expect(total == 0)
            #expect(flows[0] == 0 && flows[2] == 0 && flows[4] == 0)
            #expect(pipes.rows == [0, 1, 2])
        }

        @Test func cancellationStopsBeforeTheCapacityRead() async {
            await Task {
                let pipes = Pipes()
                var count = 0
                pipes.onRead = {
                    count += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                #expect(throws: CancellationError.self) {
                    try pipes.withTaskCancellation { $0.flow(from: 0, to: 2).maximum(capacity: .value) }
                }
                #expect(pipes.rows == [0])
                #expect(pipes.reads.isEmpty)
                #expect(count == 1)
            }.value
        }
    }
#endif
