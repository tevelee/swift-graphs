import Graphs
import Testing

@Test func sharesOptionalValuesAndEvictsLeastRecentlyRead() {
    var reads: [Int] = []
    struct Source: PropertyMap {
        let read: (Int) -> Int?
        subscript(key: Int) -> Int? { read(key) }
    }
    let map = Source {
        reads.append($0)
        return $0 == 0 ? nil : $0
    }.memoized(capacity: 2)
    let copy = map
    #expect(map[0] == nil && map[1] == 1 && copy[0] == nil)
    #expect(map[2] == 2 && map[1] == 1)
    #expect(reads == [0, 1, 2, 1])
    copy.invalidate()
    #expect(map[2] == 2 && reads.count == 5)
    let empty = map.memoized(capacity: 0)
    #expect(empty[2] == 2)
}
@Test func cancelledReadIsNotPublished() async {
    let count = await Task {
        struct Source: PropertyMap {
            let read: (Int) -> Int
            subscript(key: Int) -> Int { read(key) }
        }
        var calls = 0
        let map = Source { key in
            calls += 1
            withUnsafeCurrentTask { $0?.cancel() }
            return key
        }.memoized()
        _ = map[1]
        _ = map[1]
        return calls
    }.value
    #expect(count == 2)
}

@Test func invalidatingOneKeyDropsCachedNilAndPreservesOtherEntries() {
    var reads: [Int] = []
    let map = ComputedPropertyMap { (key: Int) -> Int? in
        reads.append(key)
        return key == 0 ? nil : key
    }.memoized(capacity: 2)
    let shared = map
    #expect(map[0] == nil && map[1] == 1)
    shared.invalidate(0)
    shared.invalidate(9)
    #expect(map[1] == 1 && map[0] == nil)
    #expect(reads == [0, 1, 0])
}

@Test func cancelledMissDoesNotDisplaceAWarmEntry() async {
    let reads = await Task {
        var reads: [Int] = []
        let map = ComputedPropertyMap { (key: Int) in
            reads.append(key)
            if key == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            return key
        }.memoized(capacity: 1)
        for key in [1, 2, 1, 2] { _ = map[key] }
        return reads
    }.value
    #expect(reads == [1, 2, 2])
}
