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

extension PropertyMapKeyTests {
    @Test(arguments: [nil, 1, 3] as [Int?])
    func aRemovalCannotDiscardAReplacementFromTheComparison(capacity: Int?) {
        let action = Action()
        let key = Key(id: 0, action: action)
        var reads = 0
        let map = ComputedPropertyMap { (_: Key) in
            reads += 1
            return reads
        }.memoized(capacity: capacity)

        #expect(map[key] == 1)
        action.onComparison = {
            action.onComparison = nil
            map.invalidate()
            #expect(map[key] == 2)
        }
        map.invalidate(key)
        #expect(map[key] == 2)
        #expect(reads == 2)
    }

    @Test(arguments: [nil, 1, 3] as [Int?], [false, true])
    func comparingAPendingKeyCannotDiscardAFreshValue(capacity: Int?, warm: Bool) {
        let action = Action()
        let pending = Key(id: warm ? 1 : 0, action: action)
        let target = Key(id: 0, action: Action())
        var reads = 0
        var duringRead: (() -> Void)?
        let map = ComputedPropertyMap { (_: Key) in
            reads += 1
            let value = reads
            duringRead?()
            return value
        }.memoized(capacity: capacity)

        if warm { _ = map[target] }
        let first = reads + 1
        duringRead = {
            duringRead = nil
            action.onComparison = {
                action.onComparison = nil
                map.invalidate()
                #expect(map[target] == first + 1)
            }
            map.invalidate(target)
        }

        #expect(map[pending] == first)
        #expect(map[target] == first + 1)
        #expect(reads == first + 1)
    }

    @Test(arguments: [nil, 65, Int.max] as [Int?])
    func growingTheCacheDoesNotRehashStoredKeys(capacity: Int?) {
        let map = ComputedPropertyMap { (key: Key) in key.id }.memoized(capacity: capacity)
        for id in 0 ..< 80 {
            let action = Action()
            #expect(map[Key(id: id, action: action)] == id)
            action.onHash = { Issue.record("Rehashed stored key \(id)") }
        }
    }

    private struct Collision: Hashable {
        let id: Int
        func hash(into hasher: inout Hasher) { hasher.combine(0) }
    }

    @Test(arguments: [nil, 1, 2, 4, 17, 65] as [Int?])
    func collidingKeysKeepIndependentValuesAndAges(capacity: Int?) {
        var reads: [Int] = []
        let map = ComputedPropertyMap { (key: Collision) -> Int? in
            reads.append(key.id)
            return key.id.isMultiple(of: 2) ? nil : key.id
        }.memoized(capacity: capacity)

        var order: [Int] = []
        var expected: [Int] = []
        let keys = Array(0 ..< 80)
        for removed in [0, 1, 40, 79, 78, 42] {
            for id in keys + [0, 2, 4, 5, 1, 3] + keys.reversed() {
                if !order.contains(id) { expected.append(id) }
                order.removeAll { $0 == id }
                order.append(id)
                if let capacity, order.count > capacity { order.removeFirst() }
                let value = map[Collision(id: id)]
                #expect(value == (id.isMultiple(of: 2) ? nil : id))
            }
            map.invalidate(Collision(id: removed))
            order.removeAll { $0 == removed }
        }
        #expect(reads == expected)
    }

    @Test func aNestedMissCanFillBothKeys() {
        var reads: [Int] = []
        var nested: (() -> Void)?
        let map = ComputedPropertyMap { (key: Int) in
            reads.append(key)
            if key == 1 { nested?() }
            return key
        }.memoized(capacity: 2)
        nested = { [weak map] in _ = map?[2] }
        for key in [1, 2, 1] { #expect(map[key] == key) }
        #expect(reads == [1, 2])
    }
}

extension PropertyMapKeyTests {
    private final class Token {
        var onRelease: (() -> Void)?
        deinit { onRelease?() }
    }

    @Test(arguments: [false, true])
    func aReleasedValueCanReadTheUpdatedMap(evict: Bool) {
        var reads: [Int] = []
        let map = ComputedPropertyMap { (key: Int) in
            reads.append(key)
            return Token()
        }.memoized(capacity: 1)
        map[0].onRelease = { [weak map] in _ = map?[1] }
        if evict {
            _ = map[1]
        } else {
            map.invalidate(0)
        }
        #expect(reads == [0, 1])
        _ = map[1]
        #expect(reads == [0, 1])
    }
}

extension PropertyMapKeyTests {
    @Test(arguments: [nil, 1, 3] as [Int?])
    func aMissingKeyCanBeInvalidatedDuringItsInitialProbe(capacity: Int?) {
        let action = Action()
        let key = Key(id: 0, action: action)
        var reads = 0
        let map = ComputedPropertyMap { (key: Key) in
            if key.id == 0 { reads += 1 }
            return reads
        }.memoized(capacity: capacity)

        if capacity == 1 { _ = map[Key(id: 1, action: action)] }
        let clear = {
            action.onHash = nil
            action.onComparison = nil
            map.invalidate(key)
        }
        if capacity == 1 { action.onComparison = clear } else { action.onHash = clear }

        #expect(map[key] == 1)
        #expect(map[key] == 2)
        #expect(map[key] == 2)
    }
}
