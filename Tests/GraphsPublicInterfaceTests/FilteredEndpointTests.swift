import Graphs
import Testing

struct FilteredEndpointTests {
    private let stored = "\u{E9}"
    private let query = "e\u{301}"

    @Test func equalNamesReachTheSameRowsAndRoutes() throws {
        func check<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == String {
            for length in [2, 3] {
                let view = graph.filterVertices { $0 == "B" || $0.utf8.count == length }
                let visible = length == 2
                #expect(view.contains(vertex: query) == visible)
                #expect(view.outDegree(of: query) == (visible ? 1 : 0))
                #expect((view.edge(from: query, to: "B") != nil) == visible)
                #expect(view.unweightedDistance(from: query, to: "B") == (visible ? 1 : nil))
            }
        }

        let graph = WeightedGraph<String, UInt>(edges: [(stored, "B", UInt(1))])
        check(graph)
        check(graph.undirected())
        check(graph.memoized())
        check(graph.filterEdges { _ in true })
        check(InlineGraph(edges: [(stored, "B")]))
        try graph.withTaskCancellation { check($0) }
        let visible = graph.filterVertices { $0.utf8.count <= 2 }
        #expect(visible.reversed().edge(from: "B", to: query) != nil)
        #expect(visible.filterVertices { _ in true }.edge(from: query, to: "B") != nil)
    }

    @Test func mixedSpellingsKeepTheOriginalParallelEdges() throws {
        let edges: [(String, String, UInt)] = [("B", stored, 5), ("B", query, 2)]
        let graph = WeightedGraph(edges: edges)
        let listed = Array(graph.edges())
        let visible = graph.filterVertices { $0.utf8.count <= 2 }
        #expect(visible.inDegree(of: query) == 2)
        #expect(Array(visible.outgoingEdges(of: "B")) == listed)
        #expect(Array(visible.edges()) == listed)
        #expect(visible.edges().map { graph[$0] } == [5, 2])
        #expect(visible.edges().map(\.destination.utf8.count) == [2, 3])
        #expect(visible.edge(from: "B", to: query) == listed.first)

        let later = graph.filterEdges { graph[$0] == 2 }.filterVertices { $0.utf8.count <= 2 }
        #expect(later.edge(from: "B", to: query) == listed.last)
        #expect(later.destination(of: listed[1]) == stored)
        #expect(visible.filterEdges { _ in true }.filterVertices { $0.utf8.count <= 2 }.edgeCount == 2)
        #expect(graph.filterVertices { $0.utf8.count != 2 }.edgeCount == 0)
    }

    @Test func aStoredNilIsDistinctFromAMissingKey() {
        let edges: [(String?, String?)] = [(nil, stored), (nil, query)]
        let graph = InlineGraph(edges: edges)
        let visible = graph.filterVertices { ($0?.utf8.count ?? 0) <= 2 }
        #expect(visible.outDegree(of: nil) == 2)
        #expect(visible.edge(from: nil, to: query) != nil)
        #expect(visible.edge(from: nil, to: "Z") == nil)
        #expect(visible.filterVertices { $0 != nil }.outDegree(of: nil) == 0)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
        @Test func aFilteredComplementUsesTheListedSpellingForBothEndpoints() throws {
            let graph = InlineGraph(vertices: [stored, "B", "C"], edges: [(stored, "B"), ("B", stored)])
            for length in [2, 3] {
                let view = graph.complement().filterVertices { $0 == "B" || $0 == "C" || $0.utf8.count == length }
                let visible = length == 2
                #expect(view.contains(vertex: query) == visible)
                #expect(view.outgoingEdges(of: query).map(\.destination) == (visible ? ["C"] : []))
                #expect(view.incomingEdges(of: query).map(\.source) == (visible ? ["C"] : []))
                #expect((view.edge(from: query, to: "C") != nil) == visible)
                #expect((view.edge(from: "C", to: query) != nil) == visible)
                try view.withTaskCancellation { checked in
                    #expect(checked.unweightedDistance(from: query, to: "C") == (visible ? 1 : nil))
                }

                let missing = view.complement().edges()
                #expect(!missing.contains(.init(source: query, destination: "C")))
                #expect(!Array(missing).contains(.init(source: query, destination: "C")))
            }
        }

        @Test func productRowsUseTheKeysOfBothFactors() {
            let left = InlineGraph(edges: [(stored, "B")])
            let right = InlineGraph(edges: [(stored, "C")])
            func check<G: IncidenceGraph & VertexListGraph>(_ graph: G, degree: Int) where G.VertexDescriptor == Pair<String, String> {
                for length in [2, 3] {
                    let view = graph.filterVertices {
                        ($0.first == "B" || $0.first.utf8.count == length) && ($0.second == "C" || $0.second.utf8.count == length)
                    }
                    for key in [Pair(query, stored), Pair(stored, query), Pair(query, query)] {
                        #expect(view.contains(vertex: key) == (length == 2))
                        #expect(view.outDegree(of: key) == (length == 2 ? degree : 0))
                    }
                }
            }

            check(left.cartesianProduct(with: right), degree: 2)
            check(left.tensorProduct(with: right), degree: 1)
            check(left.strongProduct(with: right), degree: 3)
            check(left.lexicographicProduct(with: right), degree: 3)
        }
    #endif
}
