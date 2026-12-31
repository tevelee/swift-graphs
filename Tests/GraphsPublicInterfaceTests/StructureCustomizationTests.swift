import Graphs
import Testing

struct StructureCustomizationTests {

    @Test func malformedRotationsDiscardPartialFaceWalks() {
        let rotations = [
            [0: [1], 1: [2, 0], 2: []],
            [0: [1], 1: [0], 2: [3]],
            [0: [1, 1], 1: [0, 0]],
            [0: [0]],
        ]
        for rows in rotations {
            let embedding = PlanarEmbedding(rotationSystem: rows)
            #expect(!embedding.isValid)
            #expect(embedding.faces().isEmpty)
            #expect(embedding.faceCount == 0)
            #expect(embedding.outerFace.isEmpty)
            #if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
                #expect(embedding.straightLineDrawing() == nil)
            #endif
        }
    }

    @Test func faceQueriesAgreeAcrossBridgesAndTiedComponents() {
        let embedding = PlanarEmbedding(rotationSystem: [0: [1], 1: [0, 2], 2: [1], 3: [4], 4: [3, 5], 5: [4], 6: []])
        let faces = embedding.faces()
        #expect(embedding.isValid)
        #expect(faces.map(\.count) == [4, 4])
        #expect(embedding.faceCount == 2)
        #expect(embedding.outerFace == faces.first)
    }

    @Test func faceWalksCoverEachDirectionExactlyOnce() {
        // Two triangles share the edge B–C. A pendant edge appears twice
        // in one boundary, while the isolate contributes no half-edges.
        let rows = ["A": ["B", "C"], "B": ["A", "D", "C"], "C": ["A", "B", "D"], "D": ["B", "E", "C"], "E": ["D"], "F": []]
        let embedding = PlanarEmbedding(rotationSystem: rows)
        let faces = embedding.faces()
        #expect(embedding.edgeCount == 6)
        #expect(embedding.faceCount == 3)
        #expect(embedding.outerFace.count == 6)
        #expect(faces.map(\.count).sorted() == [3, 3, 6])
        var outgoing: [String: [String]] = [:]
        for face in faces {
            for index in face.indices {
                outgoing[face[index], default: []].append(face[(index + 1) % face.count])
            }
        }
        for (vertex, neighbors) in rows {
            #expect(outgoing[vertex, default: []].sorted() == neighbors.sorted())
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
        @Test func savedAndObservedEmbeddings() throws {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 4)])
            let rotation = try #require(graph.planarEmbedding().embedding)
            #expect(rotation.straightLineDrawing()?.positions.count == 5)
            var embeddingEvents = 0
            var drawingEvents = 0
            let embedding = LeftRightPlanarEmbedding<InlineGraph<Int, SimpleEdge<Int>>>().observing { _ in embeddingEvents += 1 }
            let result = graph.planarDrawing(
                using: .chrobakPayne().embedding(using: embedding).observing { _ in drawingEvents += 1 }
            )
            #expect(result?.positions == graph.planarDrawing()?.positions)
            #expect(embeddingEvents > 0)
            #expect(drawingEvents > 0)
            #expect(PlanarEmbedding(rotationSystem: [0: [1], 1: []]).straightLineDrawing() == nil)
            #expect(PlanarEmbedding(rotationSystem: [0: [1, 1], 1: [0, 0]]).straightLineDrawing() == nil)
            #expect(PlanarEmbedding(rotationSystem: [0: [0]]).straightLineDrawing() == nil)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
        @Test func labelledMappingBacktracks() {
            let g = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            let witness = g.findIsomorphism(to: g, using: .vf2().matchingVertices { ($0 + 1) % 3 == $1 })
            #expect(witness == [0: 1, 1: 2, 2: 0])
            let refined = g.findIsomorphism(to: g, using: .weisfeilerLehman().matchingVertices { ($0 + 1) % 3 == $1 }.includingIncomingEdges())
            #expect(refined == witness)
            #expect(!g.isIsomorphic(to: g, using: .enhancedWeisfeilerLehman().matchingEdges { _, _ in false }))
        }

        @Test func arbitraryPairingsMatchPermutationOracle() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let edges = (0 ..< 3).compactMap { _ in graph.addEdge(from: a, to: b) }
            try #require(edges.count == 3)
            let index = Dictionary(uniqueKeysWithValues: zip(edges, edges.indices))
            let permutations = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
            for mask in 0 ..< 512 {
                func allowed(_ i: Int, _ j: Int) -> Bool { mask & (1 << (3 * i + j)) != 0 }
                let possible = permutations.contains { p in p.indices.allSatisfy { allowed($0, p[$0]) } }
                let actual = graph.isIsomorphic(
                    to: graph,
                    using: .vf2().matchingEdges { left, right in
                        guard let i = index[left], let j = index[right] else { return false }
                        return allowed(i, j)
                    }.observing { _ in }
                )
                #expect(actual == possible)
            }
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
