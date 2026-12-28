import Graphs
import Testing

struct IndexedPropertyMapTests {
    struct Port {
        let slot: Int
    }

    @Test func routesBetweenNonHashablePortsUseCallerAssignedSlots() {
        let links = [[1], [2], [], []]
        let graph = LazyIncidenceGraph { (port: Port) in links[port.slot].map(Port.init(slot:)) }
        let source = Port(slot: 0)
        var hops = IndexedPropertyMap(count: links.count, repeating: Int?.none, index: \Port.slot)
        graph.unweightedDistances(from: source, storingIn: &hops)
        #expect(hops[source] == 0)
        #expect(hops[Port(slot: 2)] == 2)
        #expect(hops[Port(slot: 3)] == nil)

        var more: IndexedPropertyMap<Port, Int?> = .indexed(count: links.count, repeating: nil, index: \Port.slot)
        graph.unweightedDistances(from: Port(slot: 1), storingIn: &more)
        #expect(more[source] == nil)
        #expect(more[Port(slot: 2)] == 1)
    }

    @Test func integerKeysAndMutableValuesUseIndependentSlotsAndCopies() {
        let empty = IndexedPropertyMap(count: 2, repeating: [String]())
        var labels = empty
        labels[1].append("outlet")
        #expect(labels[0].isEmpty)
        #expect(labels[1] == ["outlet"])
        #expect(empty[1].isEmpty)
    }
}
