import Graphs
import Testing

struct InvalidationDuringReadTests {
    private static let capacities: [Int?] = [nil, 1, 3]

    @Test(arguments: capacities, [false, true])
    func aReadObserverCanDiscardThePendingValue(capacity: Int?, clearAll: Bool) {
        var reads = 0
        var discard: (() -> Void)?
        let map = ComputedPropertyMap { (_: Int?) -> Int? in
            reads += 1
            return reads == 1 ? nil : reads
        }.observingReads { _, _ in discard?() }.memoized(capacity: capacity)

        discard = { [weak map] in
            if clearAll { map?.invalidate() } else { map?.invalidate(nil) }
        }
        #expect(map[nil] == nil)
        discard = nil
        #expect(map[nil] == 2)
        #expect(map[nil] == 2)
        #expect(reads == 2)
    }

    @Test(arguments: capacities)
    func aNestedRefreshSurvivesTheOlderRead(capacity: Int?) {
        var reads = 0
        var refresh: (() -> Void)?
        let map = ComputedPropertyMap { (_: Int) in
            reads += 1
            let value = reads
            if value == 1 { refresh?() }
            return value
        }.memoized(capacity: capacity)
        refresh = { [weak map] in
            map?.invalidate(0)
            #expect(map?[0] == 2)
        }
        #expect(map[0] == 1)
        #expect(map[0] == 2)
        #expect(reads == 2)
    }

    @Test func invalidatingAnOuterReadPreservesTheNestedKeyAndUnrelatedHits() {
        var reads: [Int] = []
        var visit: ((Int) -> Void)?
        let map = ComputedPropertyMap { (key: Int) in
            reads.append(key)
            visit?(key)
            return key
        }.memoized(capacity: 3)
        visit = { [weak map] key in
            if key == 1 { _ = map?[2] }
            if key == 2 { map?.invalidate(1) }
        }
        for key in [0, 1, 2, 0, 1, 2] { _ = map[key] }
        #expect(reads == [0, 1, 2, 1])
    }

    @Test func anInvalidatedMissDoesNotEvictACompletedEntry() {
        var reads: [Int] = []
        var discard: (() -> Void)?
        let map = ComputedPropertyMap { (key: Int) in
            reads.append(key)
            if key == 2 { discard?() }
            return key
        }.memoized(capacity: 1)
        discard = { [weak map] in map?.invalidate(2) }
        for key in [1, 2, 1, 2, 1] { _ = map[key] }
        #expect(reads == [1, 2, 2])
    }

    @Test(arguments: capacities)
    func invalidatingAnActiveKeyReleasesItAfterTheRead(capacity: Int?) {
        final class Key: Hashable {
            static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        var discard: ((Key) -> Void)?
        let map = ComputedPropertyMap { (key: Key) in
            discard?(key)
            return Key()
        }.memoized(capacity: capacity)
        discard = { [weak map] key in map?.invalidate(key) }
        weak var input: Key?
        weak var output: Key?
        func load() {
            let key = Key()
            input = key
            output = map[key]
        }
        load()
        withExtendedLifetime(map) {
            #expect(input == nil)
            #expect(output == nil)
        }
    }
}
