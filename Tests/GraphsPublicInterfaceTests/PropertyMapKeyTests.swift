import Graphs
import Testing

struct PropertyMapKeyTests {
    private final class Action {
        var onHash: (() -> Void)?
        var onComparison: (() -> Void)?
    }

    private struct Key: Hashable {
        let id: Int
        let action: Action

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.action.onComparison?()
            return lhs.id == rhs.id
        }

        func hash(into hasher: inout Hasher) {
            action.onHash?()
            hasher.combine(id)
        }
    }

    @Test(arguments: [nil, 1, 3] as [Int?], [false, true])
    func aComparisonCanReplaceACachedNil(capacity: Int?, clearAll: Bool) {
        let action = Action()
        let key = Key(id: 0, action: action)
        var reads = 0
        let map = ComputedPropertyMap { (_: Key) -> Int? in
            reads += 1
            return reads == 1 ? nil : reads
        }.memoized(capacity: capacity)

        #expect(map[key] == nil)
        action.onComparison = {
            action.onComparison = nil
            if clearAll { map.invalidate() } else { map.invalidate(key) }
            #expect(map[key] == 2)
        }
        #expect(map[key] == nil)
        #expect(map[key] == 2)
        #expect(reads == 2)
    }

    @Test(arguments: [false, true])
    func aHitRefreshesTheKeyAfterAnotherEntryIsRemoved(hash: Bool) {
        let action = Action()
        let keys = (0 ... 4).map { Key(id: $0, action: action) }
        var reads: [Int] = []
        let map = ComputedPropertyMap { (key: Key) in
            reads.append(key.id)
            return key.id
        }.memoized(capacity: 3)

        for key in keys.prefix(3) { _ = map[key] }
        let nested = {
            action.onHash = nil
            action.onComparison = nil
            map.invalidate(keys[0])
            _ = map[keys[3]]
            _ = map[keys[1]]
        }
        if hash { action.onHash = nested } else { action.onComparison = nested }
        #expect(map[keys[2]] == 2)
        // The last reads are now 3, 1, 2. Inserting 4 must evict 3.
        for index in [4, 2, 1, 3] { #expect(map[keys[index]] == index) }
        #expect(reads == [0, 1, 2, 3, 4, 3])
    }
}
