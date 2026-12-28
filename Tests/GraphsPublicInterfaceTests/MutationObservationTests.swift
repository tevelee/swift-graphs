import Graphs
import Testing

struct MutationObservationTests {
    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func oddVertexCountsReportTheIntegerDegreeRequiredByDirac() {
            var graph = AdjacencyList()
            let vertices = (0 ..< 3).map { _ in graph.addVertex() }
            for i in vertices.indices {
                graph.addEdge(from: vertices[i], to: vertices[(i + 1) % vertices.count])
            }
            var minima: [Int] = []
            let passes = graph.hamiltonian.satisfiesDirac(
                using: .standard().observing { event in
                    switch event {
                        case .minimumDegreeComputed(let minimum), .vertexDegreeChecked(_, _, let minimum), .vertexDegreeTooLow(_, _, let minimum):
                            minima.append(minimum)
                        default: break
                    }
                }
            )
            #expect(!passes)
            #expect(minima == [2, 2, 2])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
        private struct RejectingGraph: RandomGraphConstructible, BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            func inDegree(of vertex: Int) -> Int { 0 }
            func outDegree(of vertex: Int) -> Int { 0 }
            private var next = 0
            mutating func addVertex() -> Int {
                defer { next += 1 }
                return next
            }
            func addEdge(from source: Int, to destination: Int) -> Int? { nil }
            func remove(vertex: Int) {}
            func remove(edge: Int) {}
            func outgoingEdges(of vertex: Int) -> [Int] { [] }
            func incomingEdges(of vertex: Int) -> [Int] { [] }
            func source(of edge: Int) -> Int? { nil }
            func destination(of edge: Int) -> Int? { nil }
        }

        @Test func rejectedEdgesDoNotGenerateSuccessfulMutationEvents() {
            var additions = 0
            var degreeChanges = 0
            _ = RejectingGraph.randomGraph(
                vertexCount: 3,
                using: .erdosRenyi(edgeProbability: 1).observing { event in
                    if case .edgeAdded = event { additions += 1 }
                }
            )
            #expect(additions == 0)
            _ = RejectingGraph.randomGraph(
                vertexCount: 3,
                using: .barabasiAlbert(edgesPerVertex: 1).observing { event in
                    if case .edgeAdded = event { additions += 1 }
                    if case .degreeUpdated = event { degreeChanges += 1 }
                }
            )
            #expect(additions == 0)
            #expect(degreeChanges == 0)
        }
    #endif
}
