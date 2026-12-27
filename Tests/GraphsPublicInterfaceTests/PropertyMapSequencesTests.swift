import Graphs
import Testing

@Test func projectsSequencesThroughMaps() {
    let costs = DictionaryPropertyMap([1: 4, 2: 2, 3: 1], defaultValue: 0)
    let open = DictionaryPropertyMap([2: true], defaultValue: false)
    let list = [1, 2, 3]
    #expect(list.map(costs) == [4, 2, 1])
    #expect(list.filter(open) == [2])
    #expect(list.sorted(by: costs) == [3, 2, 1])
    #expect(list.min(by: costs) == 3)
    #expect(list.max(by: costs) == 1)
    #expect([Int]().max(by: costs) == nil)
    #expect(list.sum(of: costs) == 7)
    #expect([Int]().sum(of: costs) == 0)
}

@Test func projectsThroughGenericPropertyMaps() {
    func project<M: PropertyMap>(_ keys: [M.Key], through values: M) -> [M.Value] {
        keys.map(values)
    }
    let costs = DictionaryPropertyMap([1: 4, 2: 2], defaultValue: 0)
    #expect(project([2, 3, 1], through: costs) == [2, 0, 4])
}

@Test func compactMapReadsEachOccurrenceOnceAndKeepsPresentNilValues() {
    var reads: [Int] = []
    let labels = ComputedPropertyMap<Int, Int??> { key in
        reads.append(key)
        switch key {
            case 0: return nil
            case 1: return .some(nil)
            default: return .some(key)
        }
    }
    let keys = [0, 2, 1, 3, 0, 2]
    let stream = AnyIterator(keys.makeIterator())
    let values = stream.compactMap(labels)
    #expect(values == [2, nil, 3, 2])
    #expect(reads == keys)
}

@Test func compactMapAcceptsGenericAndErasedMaps() {
    func extract<M: PropertyMap, Value>(_ keys: [M.Key], using map: M) -> [Value] where M.Value == Value? {
        let project: (M) -> [Value] = keys.compactMap
        return project(map)
    }
    let stops = ["A", "B", "A"]
    let times = ["A": 5].propertyMap
    #expect(extract(stops, using: times) == [5, 5])
    let erased: any PropertyMap<String, Int?> = times
    #expect(stops.compactMap(erased) == [5, 5])
}

@Test func concatenatesKeyPathMapsFromDifferentElementTypes() {
    // GraphProbe builds its worker registry from four different catalogs in one expression.
    struct Entry<Kind> { let id: Int }
    let a = [Entry<Int>(id: 1)]
    let b = [Entry<Bool>(id: 2)]
    let c = [Entry<String>(id: 3)]
    let d = [Entry<Double>(id: 4)]
    let ids = a.map(\.id) + b.map(\.id) + c.map(\.id) + d.map(\.id) + [5]
    #expect(ids == [1, 2, 3, 4, 5])
}

@Test func standardSequenceCallsStillInferTheirTypes() {
    struct City {
        let name: String
        let open: Bool
    }
    let cities = [City(name: "Rome", open: true), City(name: "Paris", open: false)]
    let namesWithGaps = cities.map { $0.open ? $0.name : nil }
    #expect(namesWithGaps.compactMap { $0 } == ["Rome"])
    #expect(cities.compactMap(\.name) == ["Rome", "Paris"])
    let names = cities.filter(\.open).map(\.name)
    let selected = cities.lazy.filter(\.open).map(\.name).sorted(by: <)
    let selectedByClosure = cities.lazy.filter { city in city.open }.map { city in city.name }.sorted(by: <)
    let first = cities.map(\.name).min(by: <)
    #expect(names == ["Rome"] && selected == names && first == "Paris")
    #expect(selectedByClosure == selected)
}

@Test func sortingReadsEachOccurrenceOnceInInputOrder() {
    final class Priorities: PropertyMap {
        private(set) var reads: [Int] = []

        subscript(key: Int) -> Int {
            reads.append(key)
            return key % 2
        }
    }

    let priorities = Priorities()
    let keys = [5, 2, 1, 4, 5, 6, 3]
    var iterator = keys.makeIterator()
    let stream = AnySequence { AnyIterator { iterator.next() } }
    #expect(stream.sorted(by: priorities) == [2, 4, 6, 5, 1, 5, 3])
    #expect(priorities.reads == keys)

    let small = Priorities()
    #expect([Int]().sorted(by: small).isEmpty)
    #expect(small.reads.isEmpty)
    #expect([7].sorted(by: small) == [7])
    #expect(small.reads == [7])
}

@Test func extremaReadEachOccurrenceOnceInInputOrder() {
    let keys = [5, 2, 1, 4, 5, 6, 3]
    var reads: [Int] = []
    let priorities = ComputedPropertyMap<Int, Int> { key in
        reads.append(key)
        return key % 2
    }

    #expect(AnyIterator(keys.makeIterator()).min(by: priorities) == 2)
    #expect(reads == keys)
    reads = []
    #expect(AnyIterator(keys.makeIterator()).max(by: priorities) == 5)
    #expect(reads == keys)

    reads = []
    let empty: [Int] = []
    #expect(empty.min(by: priorities) == nil)
    #expect(empty.max(by: priorities) == nil)
    #expect(reads.isEmpty)
    #expect([7].min(by: priorities) == 7)
    #expect([8].max(by: priorities) == 8)
    #expect(reads == [7, 8])
}

@Test func extremaKeepTheFirstTiedElementEvenWhenItIsNil() {
    let keys: [Int?] = [nil, 2, 3]
    let same = ComputedPropertyMap<Int?, Int> { _ in 1 }
    #expect(keys.min(by: same) == .some(nil))
    #expect(keys.max(by: same) == .some(nil))
}
