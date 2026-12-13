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
