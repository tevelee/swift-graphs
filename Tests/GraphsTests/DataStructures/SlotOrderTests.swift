import Testing

@testable import Graphs

struct SlotOrderTests {
    private func isConsistent(_ order: SlotOrder, _ expected: [Int]) -> Bool {
        let slots = Array(order)
        guard slots == expected, Array(order.reversed()) == expected.reversed(), order.count == expected.count else { return false }
        return zip(slots, slots.dropFirst()).allSatisfy { order.isBefore($0, $1) && !order.isBefore($1, $0) }
    }

    @Test func slotsKeepTheirPlaceAmongMovesAndRemovals() {
        var random = SystemRandomNumberGenerator()
        for _ in 0 ..< 50 {
            var (order, model) = (SlotOrder(), [Int]())
            for _ in 0 ..< 60 {
                switch Int.random(in: 0 ..< 5, using: &random) {
                    case 0, 1:
                        model.append(model.count)
                        order.append()
                    case 2 where !model.isEmpty:
                        let slot = Int.random(in: 0 ..< model.count)
                        order.remove(slot)
                        // The slots after the removed one move up.
                        model = model.filter { $0 != slot }.map { $0 > slot ? $0 - 1 : $0 }
                    case let choice where model.count > 1:
                        let pivot = model.randomElement(using: &random) ?? 0
                        let moved = model.filter { $0 != pivot && Bool.random(using: &random) }
                        model.removeAll { moved.contains($0) }
                        let place = (model.firstIndex(of: pivot) ?? 0) + (choice == 3 ? 0 : 1)
                        model.insert(contentsOf: moved, at: place)
                        if choice == 3 { order.move(moved, before: pivot) } else { order.move(moved, after: pivot) }
                    default: break
                }
                let isRight = isConsistent(order, model)
                #expect(isRight)
            }
        }
    }

    /// Each move halves the space between two labels, so that it runs out soon.
    @Test func thereIsAlwaysRoomForAnotherSlot() {
        var (order, model) = (SlotOrder(), [0, 1])
        order.append()
        order.append()
        for slot in 2 ..< 3_000 {
            order.append()
            if slot % 2 == 0 {
                order.move([slot], after: 0)
                model.insert(slot, at: 1)
            } else {
                order.move([slot], before: 0)
                model.insert(slot, at: 0)
                order.move([0], before: slot)
                model.swapAt(0, 1)
            }
        }
        let isRight = isConsistent(order, model)
        #expect(isRight)
    }

    @Test func labelsRarelyChange() {
        let count = 1_000
        var order = SlotOrder(Array(0 ..< count))
        var changes = 0
        for slot in 1 ..< count {
            let labels = order.nodes.map(\.label)
            order.move([slot], after: 0)
            changes += zip(labels, order.nodes).filter { $0 != $1.label }.count
        }
        #expect(changes < 40 * count)
    }

    @Test func aGivenOrderIsKept() {
        let order = SlotOrder([3, 0, 2, 1])
        let isRight = isConsistent(order, [3, 0, 2, 1])
        #expect(isRight)
        #expect(Array(SlotOrder([])).isEmpty)
    }
}
