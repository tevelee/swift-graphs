import Graphs
import Testing

struct PropertyStorageTests {
    private enum Minutes: EdgeProperty, VertexProperty { static let defaultValue = 1 }
    private enum Lanes: EdgeProperty, VertexProperty { static let defaultValue = 1 }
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
