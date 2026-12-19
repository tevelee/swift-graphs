import Graphs
import Testing

struct BipartitionInputTests {
    /// A directed graph with independent streams for its vertices and each outgoing row.
    private final class Input: VertexListGraph, IncidenceGraph {
        let edges: [SimpleEdge<Int>]
        var vertexCount: Int { 3 }
        var listings = 0
        var opened: Set<Int> = []
        var repeated: Set<Int> = []

        init(mask: Int) {
            edges = (0 ..< 9).compactMap { bit in
                guard mask & (1 << bit) != 0 else { return nil }
                return SimpleEdge(source: bit / 3, destination: bit % 3)
            }
        }

        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((0 ..< (listings == 1 ? vertexCount : 0)).makeIterator())
        }

        func outgoingEdges(of vertex: Int) -> AnyIterator<SimpleEdge<Int>> {
            guard opened.insert(vertex).inserted else {
                repeated.insert(vertex)
                return AnyIterator { nil }
            }
            return AnyIterator(edges.filter { $0.source == vertex }.makeIterator())
        }

        func outDegree(of vertex: Int) -> Int { edges.filter { $0.source == vertex }.count }
        func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
        func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
    }

    @Test func aLoopCannotDisappearWhileIndexingIncomingEdges() {
        #expect(!Input(mask: 1).isBipartite(using: .dfs()))
    }

    @Test func dfsFollowsIncomingEdgesWithTheirOriginalOrientation() throws {
        // Vertex 0 can reach 1 only by following 1 -> 0 backwards. Vertex 2 is isolated.
        let graph = Input(mask: 1 << 3)
        var edges: [SimpleEdge<Int>] = []
        let sides = try #require(graph.bipartition(using: .dfs().observing(.edgeExamined) { edges.append($0) }))
        #expect(sides.left == [0, 2])
        #expect(sides.right == [1])
        #expect(edges == graph.edges + graph.edges)
    }

    @Test(arguments: [false, true])
    func cancellationStopsAtEachColoringEvent(depthFirst: Bool) async {
        // Three assignments, three examined vertices and both incidences of 0 -> 1.
        for stop in 1 ... 8 {
            await Task {
                var events = 0
                let completed = try? Input(mask: 2).withTaskCancellation { graph in
                    func step() {
                        events += 1
                        if events == stop { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    let result =
                        depthFirst
                        ? graph.bipartition(using: .dfs().observing { _ in step() })
                        : graph.bipartition(using: .bfs().observing { _ in step() })
                    #expect(result == nil)
                    return true
                }
                #expect(completed == nil)
                #expect(events == stop)
            }.value
        }
    }

    @Test func bothStrategiesAgreeWithEveryThreeVertexColoring() {
        for mask in 0 ..< 512 {
            let input = Input(mask: mask)
            let possible = (0 ..< 8).contains { bits in
                input.edges.allSatisfy { (bits >> $0.source) & 1 != (bits >> $0.destination) & 1 }
            }
            for depthFirst in [true, false] {
                let graph = Input(mask: mask)
                let result = depthFirst ? graph.bipartition(using: .dfs()) : graph.bipartition(using: .bfs())
                guard (result != nil) == possible, graph.listings == 1, graph.repeated.isEmpty else {
                    Issue.record("mask \\(mask), DFS \\(depthFirst), possible \\(possible), listings \\(graph.listings), repeated \\(graph.repeated)")
                    return
                }
                if let result {
                    #expect((result.left + result.right).sorted() == [0, 1, 2])
                    let left = Set(result.left)
                    #expect(input.edges.allSatisfy { left.contains($0.source) != left.contains($0.destination) })
                }
            }
        }
    }
}

extension BipartitionInputTests {
    @Test(arguments: [true, false])
    func anObservedViewUsesOneColoringPass(depthFirst: Bool) throws {
        let input = Input(mask: 1 << 3)
        var examined: [Int] = []
        let result =
            depthFirst
            ? input.bipartiteView(using: .dfs().observing(.vertexExamined) { examined.append($0) })
            : input.bipartiteView(using: .bfs().observing(.vertexExamined) { examined.append($0) })
        let view = try #require(result)
        #expect(view.leftPartition().elements == [0, 2])
        #expect(view.rightPartition().elements == [1])
        #expect(examined == [0, 1, 2])
        #expect(input.listings == 1)
        #expect(input.opened == [0, 1, 2])
        #expect(input.repeated.isEmpty)
    }
}

extension BipartitionInputTests {
    private final class Vertex: Hashable {
        var onRead: (() -> Void)?

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            lhs.onRead?()
            return lhs === rhs
        }

        func hash(into hasher: inout Hasher) {
            onRead?()
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test func interruptionAfterColoringDiscardsTheView() async {
        await Task {
            let vertices = (0 ..< 32).map { _ in Vertex() }
            let graph = InlineGraph(vertices: vertices) { _ -> [Vertex] in [] }
            var examined = 0
            _ = try? graph.withTaskCancellation { input in
                let view = input.bipartiteView(
                    using: .bfs().observing(.vertexExamined) { _ in
                        examined += 1
                        if examined == vertices.count {
                            // Even constructing the ordered sets can run client code.
                            for vertex in vertices {
                                vertex.onRead = { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        }
                    }
                )
                #expect(view == nil)
            }
            #expect(Task.isCancelled)
            #expect(examined == vertices.count)
        }.value
    }
}
