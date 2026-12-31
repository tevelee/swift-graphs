import Graphs
import Testing

struct MatchingResultTests {
    private final class Vertex: Hashable {
        var interrupt = false
        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test func generalMembershipDistinguishesUnmatchedAndUnknownVertices() {
        let pairs = GeneralMatchingResult<Int?, String>(vertices: [nil, 1, 2], pairs: [(nil, 1, "link")])
        #expect(pairs.isMatched(nil) && pairs.isMatched(1))
        #expect(!pairs.isUnmatched(nil) && !pairs.isUnmatched(1))
        #expect(!pairs.isMatched(2) && pairs.isUnmatched(2))
        #expect(!pairs.isMatched(3) && !pairs.isUnmatched(3))
    }

    @Test func checkingOneVertexDoesNotMaterializeTheMatchedSet() throws {
        final class Key: Hashable {
            var hashes = 0

            static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }
        let vertices = (0 ..< 128).map { _ in Key() }
        let links = stride(from: 0, to: vertices.count / 2, by: 2).map { (vertices[$0], vertices[$0 + 1], $0) }
        let pairs = GeneralMatchingResult(vertices: vertices, pairs: links)
        let input = InlineGraph(vertices: vertices, edges: links.map { ($0.0, $0.1) })
        let left = Set(links.map(\.0))
        let jobs = try #require(input.bipartiteView { left.contains($0) ? .left : .right })
        let saved = try #require(MatchingResult(matchingEdges: Array(input.edges()), in: jobs))
        // An unqualified reference still tests a vertex.
        let general = pairs.contains
        let bipartite = saved.contains
        for candidate in [vertices[0], vertices[127], Key()] {
            for vertex in vertices { vertex.hashes = 0 }
            let listed = candidate === vertices[0] || candidate === vertices[127]
            #expect(pairs.isMatched(candidate) == (candidate === vertices[0]))
            #expect(general(candidate) == listed)
            #expect(bipartite(candidate) == listed)
            #expect(vertices.allSatisfy { $0 === candidate || $0.hashes == 0 })
        }
    }

    private struct Pair: BipartiteGraph, IncidenceGraph {
        let interruptAtSource: Bool
        let left = Vertex()
        let right = Vertex()
        func leftPartition() -> [Vertex] { [left] }
        func rightPartition() -> [Vertex] { [right] }
        func partition(of vertex: Vertex) -> BipartitePartition? { vertex == left ? .left : .right }
        func outgoingEdges(of vertex: Vertex) -> [Int] { vertex == left ? [0] : [] }
        func source(of edge: Int) -> Vertex? {
            left.interrupt = interruptAtSource
            return left
        }
        func destination(of edge: Int) -> Vertex? {
            // A read arms cancellation on the next hash of this endpoint.
            right.interrupt = true
            return right
        }
    }

    @Test(arguments: [true, false])
    func interruptedPartnerStorageDiscardsTheMatching(interruptAtSource: Bool) async {
        await Task {
            let pair = Pair(interruptAtSource: interruptAtSource)
            _ = try? pair.withTaskCancellation { graph in
                #expect(MatchingResult(matchingEdges: [0], in: graph) == nil)
            }
            #expect(Task.isCancelled)
            #expect(pair.right.interrupt == !interruptAtSource)
            #expect(MatchingResult(matchingEdges: [0], in: pair)?.partner(of: pair.left) == pair.right)
        }.value
    }

    // Generic clients can select by identity without requiring hashable incidences.
    private func retain<G: UndirectedIncidenceGraph>(_ graph: G, _ edge: G.EdgeDescriptor) -> SelectedEdges<G>
    where G.VertexDescriptor: Hashable {
        graph.retainingEdges([edge])
    }

    @Test func aDifferentParallelLinkCannotStandInForTheMatchedPair() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 3)
            (0, 1, 7)
        }
        let edges = Array(graph.edges())
        let view = try #require(BipartiteGraphView(graph))
        let first = try #require(MatchingResult(matchingEdges: [edges[0]], in: view))
        let second = try #require(MatchingResult(matchingEdges: [edges[1]], in: view))
        let general = GeneralMatchingResult(vertices: [0, 1], pairs: [(0, 1, edges[0])])
        for vertex in 0 ... 1 {
            let selected = try #require(first.outgoingEdges(of: vertex).first)
            let other = try #require(second.outgoingEdges(of: vertex).first)
            #expect(selected.base != other.base)
            #expect(first.contains(edge: selected) && !first.contains(edge: other))
            #expect(general.contains(edge: selected) && !general.contains(edge: other))
            #expect(first.source(of: selected) == vertex)
            #expect(first.destination(of: selected) == 1 - vertex)
            #expect(general.source(of: selected) == vertex)
            #expect(first.source(of: other) == nil)
            #expect(first.destination(of: other) == nil)
            #expect(general.source(of: other) == nil)
            #expect(general.destination(of: other) == nil)
            #expect(retain(first, other).edgeCount == 0)
            #expect(retain(first, selected).edgeCount == 1)
            #expect(first.induced(byEdges: [other]).vertexCount == 0)
            #expect(first.induced(byEdges: [selected]).edgeCount == 1)
        }
    }

    @Test func opaqueEdgesRemainValidOnCopiesAndWithinTheirMatching() throws {
        struct Link { let number: Int }
        let first = GeneralMatchingResult(vertices: [0, 1], pairs: [(0, 1, Link(number: 7))])
        let second = GeneralMatchingResult(vertices: [0, 1], pairs: [(0, 1, Link(number: 8))])
        let copy = first
        for vertex in 0 ... 1 {
            let edge = try #require(first.outgoingEdges(of: vertex).first)
            #expect(copy.contains(edge: edge))
            #expect(!second.contains(edge: edge))
            #expect(copy.source(of: edge) == vertex)
            #expect(copy.destination(of: edge) == 1 - vertex)
            #expect(copy.induced(byEdges: [edge]).edgeCount == 1)
            #expect(second.source(of: edge) == nil)
            #expect(second.destination(of: edge) == nil)
            let rejected = second.retainingEdges([edge])
            #expect(rejected.vertexCount == 2)
            #expect(rejected.edgeCount == 0)
            #expect(rejected.outDegree(of: vertex) == 0)
            #expect(copy.retainingEdges([edge]).outDegree(of: 1 - vertex) == 1)
            #expect(second.induced(byEdges: [edge]).vertexCount == 0)
        }
    }

    @Test func rejectingAForeignPairKeepsTheNextValidSelection() throws {
        struct Link {}
        let matching = GeneralMatchingResult<Int?, Link>(vertices: [nil, 1, 2, 3], pairs: [(1, 2, Link()), (nil, 3, Link())])
        let other = GeneralMatchingResult<Int?, Link>(vertices: [1, 2], pairs: [(1, 2, Link())])
        let foreign = try #require(other.outgoingEdges(of: 1).first)
        let valid = try #require(matching.outgoingEdges(of: nil).first)
        #expect(matching.contains(vertex: nil))
        #expect(matching.contains(edge: valid))
        #expect(!matching.contains(edge: foreign))
        let retained = matching.retainingEdges([foreign, valid])
        #expect(retained.edgeCount == 1)
        #expect(retained.outDegree(of: 1) == 0)
        #expect(retained.outDegree(of: nil) == 1)
        #expect(retained.outDegree(of: 3) == 1)
    }

    @Test func matchingEdgesDeterminePartnersInBothDirections() throws {
        var graph = KeyedGraph<String, NoValue, Int>()
        for key in ["A", "B", "C", "D", "E"] { graph.addVertex(key) }
        let forward = graph.addEdge(from: "A", to: "B", value: 1)
        let reverse = graph.addEdge(from: "D", to: "C", value: 1)
        let view = try #require(BipartiteGraphView(graph))
        let single = try #require(MatchingResult(matchingEdges: [forward], in: view))
        #expect(single.partner(of: "A") == "B" && single.partner(of: "B") == "A")
        let result = try #require(MatchingResult(matchingEdges: [forward, reverse], in: view))
        #expect(result.matchingSize == 2)
        #expect(result.treeCount == 3 && result.vertexCount == 5)
        #expect(result.vertices() == ["A", "B", "C", "D", "E"])
        #expect(result.edges().map(\.base) == [forward, reverse])
        #expect(result.outDegree(of: "E") == 0)
        #expect(result.distanceSums() == ["A": 1, "B": 1, "C": 1, "D": 1, "E": 0])
        let cd = try #require(result.edge(from: "C", to: "D"))
        let dc = try #require(result.edge(from: "D", to: "C"))
        #expect(cd.base == reverse && dc.base == reverse)
        #expect(result.edgeIdentity(of: cd) == result.edgeIdentity(of: dc))
        #expect(result.incomingEdges(of: "D") == [cd])
        #expect(result.path(from: "A", to: "D") == nil)
        #expect(result.matchingEdges == [forward, reverse])
        #expect(result.partner(of: "A") == "B" && result.partner(of: "B") == "A")
        #expect(result.partner(of: "C") == "D" && result.partner(of: "D") == "C")
        #expect(result.unmatchedVertices == ["E"])
        #expect(MatchingResult(matchingEdges: [forward, forward], in: view) == nil)
        let empty = try #require(MatchingResult(matchingEdges: [], in: view))
        #expect(empty.treeCount == 5)
        #expect(empty.matchedVertices.isEmpty)
        #expect(empty.unmatchedVertices.count == 5)
    }
}
