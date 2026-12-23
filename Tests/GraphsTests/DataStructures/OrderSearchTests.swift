import Testing

@testable import Graphs

struct OrderSearchTests {
    /// The search meets the vertices in a random order and has to continue with the one that is nearest to its start.
    @Test(arguments: [false, true])
    func theNearestVertexIsNext(isBackward: Bool) {
        let count = 200
        let order = SlotOrder(Array(0 ..< count).shuffled())
        let places = isBackward ? order.reversed() : Array(order)
        let others = Array(places.dropFirst())
        var search = OrderSearch(from: places[0], in: order, edgeCount: others.count, isBackward: isBackward)
        for slot in others.shuffled() { search.visit(slot, in: order, edgeCount: 1) }

        var visits: [Int] = []
        while let stop = search.current {
            visits.append(stop.slot)
            // Its only edge leads back to the start.
            search.visit(places[0], in: order, edgeCount: others.count)
        }
        #expect(visits == others)
        #expect(search.visited.count == count)
    }
}
