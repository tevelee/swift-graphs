import Graphs
import Testing

struct PartitionDemandTests {
    private final class Board: BipartiteGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var providers: [BipartitePartition] = []
        var iterators: [BipartitePartition] = []
        let workers = AnyIterator([0, 1].makeIterator())
        let jobs = AnyIterator([2, 3].makeIterator())
        var onLeftEnd: () -> Void = {}

        func partition(of vertex: Int) -> BipartitePartition? {
            switch vertex {
                case 0, 1: .left
                case 2, 3: .right
                default: nil
            }
        }

        func leftPartition() -> AnySequence<Int> {
            providers.append(.left)
            return AnySequence {
                self.iterators.append(.left)
                return AnyIterator {
                    let value = self.workers.next()
                    if value == nil { self.onLeftEnd() }
                    return value
                }
            }
        }

        func rightPartition() -> AnySequence<Int> {
            providers.append(.right)
            return AnySequence {
                self.iterators.append(.right)
                // Opening an iterator can consume its first value even before next().
                var buffered = self.jobs.next()
                return AnyIterator {
                    if let first = buffered {
                        buffered = nil
                        return first
                    }
                    return self.jobs.next()
                }
            }
        }
    }

    @Test func aLeftPrefixLeavesTheOtherCursorUntouched() {
        let board = Board()
        let members = board.allVertices()
        var iterator = members.makeIterator()
        #expect(board.providers.isEmpty && board.iterators.isEmpty)
        #expect(iterator.next() == 0)
        #expect(iterator.next() == 1)
        #expect(board.providers == [.left])
        #expect(board.iterators == [.left])
        #expect(Array(board.rightPartition()) == [2, 3])
    }

    @Test func continuingIntoTheRightSideOpensItOnce() {
        let board = Board()
        var iterator = board.allVertices().makeIterator()
        #expect(iterator.next() == 0)
        #expect(iterator.next() == 1)
        #expect(iterator.next() == 2)
        #expect(iterator.next() == 3)
        #expect(iterator.next() == nil)
        #expect(iterator.next() == nil)
        #expect(board.providers == [.left, .right])
        #expect(board.iterators == [.left, .right])
    }

    @Test @MainActor func aStoppedIteratorCannotOpenPartitionsInAnotherTask() async throws {
        let board = Board()
        let members = try board.withTaskCancellation { $0.allVertices() }
        // Both tasks must advance the same cursor.
        let iterator = AnyIterator(members.makeIterator())
        await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(iterator.next() == nil)
        }.value
        #expect(iterator.next() == nil)
        #expect(board.providers.isEmpty && board.iterators.isEmpty)
        #expect(Array(members) == [0, 1, 2, 3])
    }

    @Test func cancellationAtTheEndOfTheLeftSidePreservesTheRightSide() async {
        await Task {
            let board = Board()
            board.onLeftEnd = { withUnsafeCurrentTask { $0?.cancel() } }
            #expect(throws: CancellationError.self) {
                try board.withTaskCancellation { checked in
                    #expect(Array(checked.allVertices()) == [0, 1])
                }
            }
            #expect(board.providers == [.left])
            #expect(board.iterators == [.left])
            #expect(Array(board.rightPartition()) == [2, 3])
        }.value
    }
}
