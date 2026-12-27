import Graphs
import Testing

struct DefaultVertexValueTests {
    @Test func onlyMissingKeysEvaluateTheDefault() {
        var calls = 0
        func initial() -> Int {
            calls += 1
            return 10
        }
        var graph = KeyedGraph<String, Int, Int>()
        let fallback = graph["A", default: initial()]
        #expect(fallback == 10)
        #expect(graph.vertexCount == 0)
        #expect(calls == 1)
        graph["A", default: initial()] += 2
        graph["A", default: initial()] += 3
        let stored = graph["A", default: initial()]
        #expect(stored == 15)
        #expect(calls == 2)
    }

    @Test func editsPreserveVertexOrderAndIncidentEdges() {
        var graph = KeyedGraph<String, Int, Int>()
        graph["A"] = 0
        graph["B"] = 1
        graph.addEdge(from: "A", to: "B", value: 2)
        graph.addEdge(from: "A", to: "A", value: 3)
        graph.addEdge(from: "A", to: "B", value: 4)
        let before = graph
        graph["A", default: 10] += 1
        graph["B", default: 10] += 1
        graph["C", default: 10] += 1
        graph[from: "A", to: "B", default: 10] += 1

        #expect(Array(graph.vertices()) == ["A", "B", "C"])
        #expect(graph.vertices().map { graph[$0] } == [1, 2, 11])
        #expect(graph.outgoingEdges(of: "A") == before.outgoingEdges(of: "A"))
        #expect(graph.incomingEdges(of: "B") == before.incomingEdges(of: "B"))
        #expect(graph.edges().map { graph[$0] } == [3, 3, 4])
        #expect(before["A"] == 0 && before["C"] == nil)
        #expect(before.edges().map { before[$0] } == [2, 3, 4])
    }

    @Test func aStoredNilIsDistinctFromAMissingVertex() {
        var graph = KeyedGraph<Int?, Int?, NoValue>()
        graph[nil, default: 1] = nil
        #expect(graph.contains(vertex: nil))
        #expect(graph[nil, default: 2] == nil)
        #expect(graph[1, default: 2] == 2)
        graph[nil] = nil
        #expect(graph.vertexCount == 0)
    }

    @Test func throwingMutationKeepsTheEdits() {
        enum Stop: Error { case requested }
        func edit(_ list: inout [Int]) throws {
            list.append(2)
            throw Stop.requested
        }
        var graph = KeyedGraph<String, [Int], NoValue>()
        #expect(throws: Stop.requested) { try edit(&graph["A", default: [1]]) }
        #expect(graph["A"] == [1, 2])
        #expect(throws: Stop.requested) { try edit(&graph["A", default: []]) }
        #expect(graph["A"] == [1, 2, 2])
    }

    @Test func repeatedEditsDetachOnlyFromASnapshot() {
        final class Buffer {}
        struct Record {
            var buffer = Buffer()
            var copies = 0
            mutating func update() {
                if !isKnownUniquelyReferenced(&buffer) {
                    copies += 1
                    buffer = Buffer()
                }
            }
        }

        var graph = KeyedGraph<String, Record, NoValue>()
        for _ in 0 ..< 64 { graph["A", default: Record()].update() }
        let snapshot = graph
        for _ in 0 ..< 64 { graph["A", default: Record()].update() }
        #expect(snapshot["A"]?.copies == 0)
        #expect(graph["A"]?.copies == 1)
    }
}
