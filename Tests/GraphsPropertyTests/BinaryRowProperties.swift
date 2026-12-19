import Graphs
import Testing

struct BinaryRowProperties {
    // All three-query schedules over the four possible sets of occupied
    // positions. Original child identities also distinguish the two orders.
    @Test func mirroredQueriesReuseExactlyOnePair() {
        for mask in 0 ..< 4 {
            let original = [1, 2].filter { mask & $0 != 0 }
            let expected = Array(original.reversed())
            for schedule in 0 ..< 125 {
                var calls: [Int] = []
                let tree = LazyBinaryTree(root: 0) { vertex in
                    calls.append(vertex)
                    guard vertex == 0 else { return (nil, nil) }
                    return (original.contains(1) ? 1 : nil, original.contains(2) ? 2 : nil)
                }.mirrored().memoized(capacity: 1)
                for divisor in [1, 5, 25] {
                    let query = schedule / divisor % 5
                    let valid: Bool
                    switch query {
                        case 0:
                            let pair = tree.binaryEdges(of: 0)
                            valid =
                                pair.left?.destination == (mask & 2 == 0 ? nil : 2)
                                && pair.right?.destination == (mask & 1 == 0 ? nil : 1)
                        case 1:
                            valid = tree.outgoingEdges(of: 0).map(\.destination) == expected
                        default:
                            let target = query - 1
                            valid = tree.edge(from: 0, to: target)?.destination == original.first { $0 == target }
                    }
                    guard valid, calls == [0] else {
                        Issue.record("Mask \(mask), schedule \(schedule), query \(query), generations \(calls)")
                        return
                    }
                }
            }
        }
    }
}
