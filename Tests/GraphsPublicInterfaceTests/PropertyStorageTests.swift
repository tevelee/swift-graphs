import Graphs
import Testing

struct PropertyStorageTests {
    private enum Minutes: EdgeProperty, VertexProperty { static let defaultValue = 1 }
    private enum Lanes: EdgeProperty, VertexProperty { static let defaultValue = 1 }
    private enum Seats: EdgeProperty, VertexProperty { static let defaultValue = 1 }
    private enum Closures: EdgeProperty, VertexProperty { static let defaultValue: [String] = ["none"] }
    private enum Toll: EdgeProperty, VertexProperty { static let defaultValue: Int? = 5 }

    @Test func propertiesWithTheSameValueTypeStaySeparate() {
        var values = EdgePropertyValues()
        values[Minutes.self] = 12
        #expect(values[Minutes.self] == 12)
        #expect(values[Lanes.self] == 1)
        values[Lanes.self] += 2
        #expect(values[Minutes.self] == 12)
        #expect(values[Lanes.self] == 3)
    }

    @Test func aStoredNilReplacesTheDefault() {
        var values = VertexPropertyValues()
        #expect(values[Toll.self] == 5)
        values[Toll.self] = nil
        #expect(values[Toll.self] == nil)
    }

    @Test func changingACopyLeavesTheOriginalAlone() {
        var original = AdjacencyList()
        let stop = original.addVertex()
        let road = original.addEdge(from: stop, to: stop)!
        original[road][Minutes.self] = 10
        original[road][Closures.self].append("Monday")
        original[stop][Closures.self] = ["Sunday"]

        var copy = original
        copy[road][Minutes.self] += 5
        copy[road][Closures.self].append("Tuesday")
        copy[road][Lanes.self] = 4
        copy[stop][Closures.self] = []
        original[road][Toll.self] = nil

        #expect(original[road][Minutes.self] == 10)
        #expect(original[road][Closures.self] == ["none", "Monday"])
        #expect(original[road][Lanes.self] == 1)
        #expect(original[stop][Closures.self] == ["Sunday"])
        #expect(copy[road][Minutes.self] == 15)
        #expect(copy[road][Closures.self] == ["none", "Monday", "Tuesday"])
        #expect(copy[road][Toll.self] == 5)
        #expect(copy[stop][Closures.self].isEmpty)
    }

    // The storage of a record depends on how many properties it holds.
    @Test(arguments: 0 ... 3) func copiesWithAnyNumberOfPropertiesAreIndependent(count: Int) {
        func read(_ values: EdgePropertyValues) -> [Int] {
            [values[Minutes.self], values[Lanes.self], values[Seats.self]]
        }
        let changes: [(inout EdgePropertyValues) -> Void] = [
            { $0[Minutes.self] += 1 }, { $0[Lanes.self] += 1 }, { $0[Seats.self] += 1 },
        ]
        var original = EdgePropertyValues()
        for change in changes.prefix(count) { change(&original) }
        let expected = (0 ..< 3).map { $0 < count ? 2 : 1 }

        var changed = original
        for change in changes.reversed() { change(&changed) }
        var replaced = original
        replaced[Lanes.self] = 7

        #expect(read(original) == expected)
        #expect(read(changed) == expected.map { $0 + 1 })
        #expect(read(replaced) == [expected[0], 7, expected[2]])
    }

    @Test func aFailedChangeKeepsTheValueItReached() {
        struct Stopped: Error {}
        var values = EdgePropertyValues()
        func change(_ closures: inout [String]) throws {
            closures.append("Monday")
            throw Stopped()
        }
        #expect(throws: Stopped.self) { try change(&values[Closures.self]) }
        #expect(values[Closures.self] == ["none", "Monday"])
    }
}
