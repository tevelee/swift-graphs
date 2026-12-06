import Graphs
import Testing

struct BorrowedReachabilityTests {
    #if compiler(>=6.0)
        private struct LeasedRoutes: ~Copyable {
            var exits: [[Int]]
            let returnToPool: ([[Int]]) -> Void

            deinit { returnToPool(exits) }

            func reachable(from start: Int) -> Set<Int> {
                reachableVertices(from: start) { vertex, visit in
                    for next in self.exits[vertex] { visit(next) }
                }
            }
        }

        @Test func reachabilityBorrowsTheLeaseAndReturnsAnOwnedSet() {
            var returnedTables: [[[Int]]] = []
            let reachable: Set<Int>
            do {
                var routes = LeasedRoutes(exits: [[1], [0], []]) { returnedTables.append($0) }
                reachable = routes.reachable(from: 0)
                routes.exits[1].append(2)
                #expect(routes.reachable(from: 0) == [0, 1, 2])
            }
            #expect(reachable == [0, 1])
            #expect(returnedTables == [[[1], [0, 2], []]])
        }
    #endif

    #if compiler(>=6.2)
        @Test func reachabilityReadsTemporaryAdjacencyBuffers() {
            func reachable(offsets: Span<Int>, neighbors: Span<Int>) -> Set<Int> {
                reachableVertices(fromAnyOf: [0, 3, 0]) { vertex, visit in
                    for index in offsets[vertex] ..< offsets[vertex + 1] {
                        visit(neighbors[index])
                    }
                }
            }

            let reached = reachable(
                offsets: ContiguousArray([0, 2, 3, 3, 4, 4]).span,
                neighbors: ContiguousArray([1, 2, 0, 2]).span
            )
            #expect(reached == [0, 1, 2, 3])
        }
    #endif
}
