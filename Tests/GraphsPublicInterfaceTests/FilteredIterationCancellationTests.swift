import Graphs
import Testing

struct FilteredIterationCancellationTests {
    struct Input: VertexListGraph, EdgeListGraph, BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let size: Int
        func vertices() -> Range<Int> { 0 ..< size }
        func edges() -> Range<Int> { 0 ..< size }
        func outgoingEdges(of vertex: Int) -> Range<Int> { 0 ..< (vertex == 0 ? size : 0) }
        func incomingEdges(of vertex: Int) -> Range<Int> { 0 ..< (vertex == 1 ? size : 0) }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
    }

    enum Read: CaseIterable {
        case vertices, vertexCount, edges, edgeCount, outgoing, incoming, neighbors, outDegree, inDegree
    }

    @Test(arguments: Read.allCases)
    func cancellationEndsAScanEvenIfNothingMatches(_ read: Read) async {
        await Task {
            var inspected: [Int] = []
            func reject(_ item: Int) -> Bool {
                inspected.append(item)
                if item == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return false
            }

            let graph = Input(size: 8)
            let listing = read == .vertices || read == .vertexCount
            let filtered = listing ? graph.filterVertices(where: reject) : graph.filterEdges(where: reject)
            let finished: Void? = try? filtered.withTaskCancellation { checked in
                switch read {
                    case .vertices: #expect(Array(checked.vertices()).isEmpty)
                    case .vertexCount: #expect(checked.vertexCount == 0)
                    case .edges: #expect(Array(checked.edges()).isEmpty)
                    case .edgeCount: #expect(checked.edgeCount == 0)
                    case .outgoing: #expect(Array(checked.outgoingEdges(of: 0)).isEmpty)
                    case .incoming: #expect(Array(checked.incomingEdges(of: 1)).isEmpty)
                    case .neighbors: #expect(Array(checked.adjacentVertices(of: 0)).isEmpty)
                    case .outDegree: #expect(checked.outDegree(of: 0) == 0)
                    case .inDegree: #expect(checked.inDegree(of: 1) == 0)
                }
            }
            #expect(finished == nil)
            #expect(inspected == [0, 1, 2])

            inspected.removeAll()
            if listing {
                _ = Array(filtered.vertices())
            } else {
                _ = Array(filtered.outgoingEdges(of: 0))
            }
            #expect(inspected == Array(0 ..< 8))
        }.value
    }

    @Test(arguments: [false, true])
    func cancellingAnEarlierPredicateSkipsTheRestOfTheChain(vertices: Bool) async {
        await Task {
            var later = 0
            let cancel: (Int) -> Bool = { _ in
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            let observe: (Int) -> Bool = { _ in
                later += 1
                return true
            }
            let graph = Input(size: 8)
            let view =
                vertices
                ? graph.filterVertices(where: cancel).filterVertices(where: observe)
                : graph.filterEdges(where: cancel).filterEdges(where: observe)
            let finished: Void? = try? view.withTaskCancellation { checked in
                #expect(Array(checked.outgoingEdges(of: 0)).isEmpty)
            }
            #expect(finished == nil)
            #expect(later == 0)
        }.value
    }

    private enum Fee: EdgeProperty { static let defaultValue = 0 }
    private enum Label: VertexProperty { static let defaultValue = 0 }

    @Test(arguments: [false, true])
    func cancellingAnInnerSortSkipsTheOuterFilter(reversed: Bool) async {
        await Task {
            var comparisons = 0
            var candidates: [Int] = []
            let filtered = Input(size: 8).orderingOutgoingEdges { left, right in
                comparisons += 1
                if comparisons == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return left > right
            }.filterEdges { edge in
                candidates.append(edge)
                return edge.isMultiple(of: 2)
            }.filterVertices { _ in true }
            let finished: Void?
            if reversed {
                finished = try? filtered.reversed().withTaskCancellation { view in
                    #expect(Array(view.incomingEdges(of: 0)).isEmpty)
                }
            } else {
                finished = try? filtered.withTaskCancellation { view in
                    #expect(view.outDegree(of: 0) == 0)
                }
            }
            #expect(finished == nil)
            #expect(comparisons == 1)
            #expect(candidates.isEmpty)
            #expect(Array(filtered.outgoingEdges(of: 0)) == [6, 4, 2, 0])
        }.value
    }

    enum Wrapper: CaseIterable {
        case properties, indexed, bipartite
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            case acyclic
        #endif
    }

    @Test(arguments: Wrapper.allCases)
    func forwardingViewsKeepTheFilterCancellableWithoutRevalidation(_ wrapper: Wrapper) async throws {
        try await Task {
            var inspecting = false
            var inspected: [Int] = []
            let graph = Input(size: 8).filterEdges { edge in
                if inspecting {
                    inspected.append(edge)
                    if edge == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                return false
            }
            func check<G: IncidenceGraph>(_ view: G) where G.VertexDescriptor == Int {
                inspecting = true
                let finished: Void? = try? view.withTaskCancellation { checked in
                    #expect(inspected.isEmpty)
                    #expect(Array(checked.outgoingEdges(of: 0)).isEmpty)
                }
                #expect(finished == nil)
                #expect(inspected == [0, 1])
            }
            switch wrapper {
                case .properties:
                    check(
                        graph.withVertexProperty(for: Label.self) { _, _ in
                            Issue.record("Reading a row evaluated a vertex property")
                            return 0
                        }.withEdgeProperty(for: Fee.self) { _, _ in
                            Issue.record("Reading a row evaluated an edge property")
                            return 0
                        }
                    )
                case .indexed: check(graph.indexingIncomingEdges())
                case .bipartite: check(try #require(graph.bipartiteView { $0 == 0 ? .left : .right }))
                #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                    case .acyclic: check(try #require(graph.acyclicView()))
                #endif
            }
        }.value
    }
}
