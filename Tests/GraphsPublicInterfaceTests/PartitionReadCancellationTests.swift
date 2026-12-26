import Graphs
import Testing

struct PartitionReadCancellationTests {
    @Test func cachedPartitionsRespectTheReadingTask() async throws {
        try await Task {
            let roads = InlineGraph(edges: [(0, 1), (2, 3)])
            let plain = try #require(roads.bipartiteView())
            let checked = try roads.withTaskCancellation { $0 }
            let cached = try #require(checked.bipartiteView())
            let wrapped = try plain.withTaskCancellation { $0 }
            let selected = cached.induced(by: [0, 1])
            let left = selected.leftPartition()
            let right = selected.rightPartition()

            let members = cached.allVertices()
            #expect(Array(members) == [0, 2, 1, 3])
            var iterator = members.makeIterator()
            #expect(iterator.next() == 0)
            #expect(selected.partition(of: 0) == .left)
            withUnsafeCurrentTask { $0?.cancel() }

            #expect(iterator.next() == nil)
            #expect(Array(members).isEmpty)
            #expect(Array(cached.allVertices()).isEmpty)
            #expect(cached.partition(of: 0) == nil)
            #expect(wrapped.partition(of: 1) == nil)
            #expect(selected.partition(of: 0) == nil)
            #expect(Array(left).isEmpty)
            #expect(Array(right).isEmpty)
            #expect(Array(plain.allVertices()) == [0, 2, 1, 3])
            #expect(plain.partition(of: 1) == .right)
        }.value
    }

    @Test func cancellationInTheBasePartitionLookupDiscardsTheAnswer() async {
        struct Sides: BipartiteGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            func leftPartition() -> [Int] { [0] }
            func rightPartition() -> [Int] { [1] }
            func partition(of vertex: Int) -> BipartitePartition? {
                withUnsafeCurrentTask { $0?.cancel() }
                return vertex == 0 ? .left : .right
            }
        }
        await Task {
            _ = #expect(throws: CancellationError.self) {
                try Sides().withTaskCancellation { graph in
                    #expect(graph.partition(of: 0) == nil)
                }
            }
        }.value
    }

    @Test(arguments: ["left", "right", "lookup"])
    func cancellingAFilterDiscardsItsLastMatch(operation: String) async throws {
        try await Task {
            let roads = InlineGraph(edges: [(0, 1), (2, 3)])
            let checked = try roads.withTaskCancellation { $0 }
            let cached = try #require(checked.bipartiteView())
            var calls = 0
            let filtered = cached.filterVertices { _ in
                calls += 1
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            switch operation {
                case "left": #expect(Array(filtered.leftPartition()).isEmpty)
                case "right": #expect(Array(filtered.rightPartition()).isEmpty)
                default: #expect(filtered.partition(of: 0) == nil)
            }
            #expect(calls == 1)
        }.value
    }
}
