import Graphs
import Testing

struct DensePropertyMapFillTests {
    @Test func aSecondSearchStartsWithNoDiscoveredVertices() {
        let routes = InlineGraph(edges: [("Depot", "Park"), ("Park", "School")])
        var hops = routes.vertexIndex().map(repeating: Int?.none)
        routes.unweightedDistances(from: "Depot", storingIn: &hops)
        let first = hops
        hops.fill(with: nil)
        routes.unweightedDistances(from: "Park", storingIn: &hops)
        #expect(hops["Depot"] == nil)
        #expect(hops["Park"] == 0)
        #expect(hops["School"] == 1)
        #expect(first["Depot"] == 0)
        #expect(first["School"] == 2)
    }

    @Test func fillingSlotsNeverCallsTheIndex() {
        struct Key { let slot: Int }
        var lookups = 0
        var labels = IndexedPropertyMap(count: 4, repeating: [0]) { (key: Key) in
            lookups += 1
            return key.slot
        }
        labels.fill(with: [1])
        #expect(lookups == 0)
        labels[Key(slot: 2)].append(2)
        for slot in 0 ..< 4 {
            #expect(labels[Key(slot: slot)] == (slot == 2 ? [1, 2] : [1]))
        }
        var empty = IndexedPropertyMap(count: 0, repeating: 0)
        empty.fill(with: 1)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func aGridViewKeepsTheWholeGridLayout() {
            let grid = GridGraph(width: 3, height: 2)
            let row = grid.filterVertices { $0.y == 0 }
            var cells = row.vertexMap(repeating: 0)
            let snapshot = cells
            cells.fill(with: 9)
            cells[.init(x: 2, y: 1)] = 4
            for vertex in grid.vertices() {
                #expect(cells[vertex] == (vertex.x == 2 && vertex.y == 1 ? 4 : 9))
                #expect(snapshot[vertex] == 0)
            }
        }
    #endif
}
