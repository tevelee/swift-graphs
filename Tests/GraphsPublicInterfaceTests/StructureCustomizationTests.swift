import Graphs
import Testing

struct StructureCustomizationTests {

    @Test func savedAndObservedEmbeddings() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 4)])
        let rotation = try #require(graph.planarEmbedding().embedding)
        #expect(rotation.straightLineDrawing()?.positions.count == 5)
        var events = 0
        let result = graph.planarDrawing(using: .chrobakPayne().embedding(using: .leftRight().observing { _ in events += 1 }))
        #expect(result?.positions == graph.planarDrawing()?.positions && events > 0)
        #expect(PlanarEmbedding(rotationSystem: [0: [1], 1: []]).straightLineDrawing() == nil)
        #expect(PlanarEmbedding(rotationSystem: [0: [1, 1], 1: [0, 0]]).straightLineDrawing() == nil)
        #expect(PlanarEmbedding(rotationSystem: [0: [0]]).straightLineDrawing() == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
        @Test func labelledMappingBacktracks() {
            let g = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            let witness = g.findIsomorphism(to: g, using: .vf2().matchingVertices { ($0 + 1) % 3 == $1 })
            #expect(witness == [0: 1, 1: 2, 2: 0])
            let refined = g.findIsomorphism(to: g, using: .weisfeilerLehman().matchingVertices { ($0 + 1) % 3 == $1 }.includingIncomingEdges())
            #expect(refined == witness)
            #expect(!g.isIsomorphic(to: g, using: .enhancedWeisfeilerLehman().matchingEdges { _, _ in false }))
        }

        @Test func parallelEdgesNeedABijection() {
            var g = AdjacencyList()
            let a = g.addVertex()
            let b = g.addVertex()
            let first = g.addEdge(from: a, to: b)
            g.addEdge(from: a, to: b)
            #expect(g.edgeCount == 2)
            #expect(g.isIsomorphic(to: g, using: .vf2().matchingEdges { $0 == first || $1 == first }))
            #expect(!g.isIsomorphic(to: g, using: .weisfeilerLehman().matchingEdges { _, right in right == first }))
            let loop = InlineGraph(edges: [(0, 0)])
            #expect(!loop.isIsomorphic(to: loop, using: .vf2().matchingEdges { _, _ in false }))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
        @Test func styleDOT() throws {
            var g = AdjacencyList()
            let a = g.addVertex()
            let b = g.addVertex()
            g.addEdge(from: a, to: b)
            let dot = try GraphFormatter().string(
                from: g,
                using: .dot()
                    .nodeAttributes { _ in ["color": "red"] }
                    .nodeAttributes { v in ["color": "green", "label": v == a ? "a\"b" : "b"] }
                    .edgeAttributes { _ in ["penwidth": "3"] }
            )
            #expect(dot.contains("green") && !dot.contains("red"))
            #expect(dot.contains("penwidth") && dot.contains("a\\\"b"))
        }
    #endif

}
