import Graphs
import Testing

struct DensePropertyMapValuesTests {
    @Test func publishingSlotsLeavesTheIndexOnItsOwner() async {
        final class Offset {
            var reads = 0

            func slot(for key: String) -> Int {
                reads += 1
                return key.count
            }
        }

        let offset = Offset()
        var scores = IndexedPropertyMap(count: 4, repeating: -1, index: offset.slot(for:))
        scores["a"] = 1
        scores["b"] = 2
        scores["abc"] = 3
        let reads = offset.reads
        let published = scores.values
        scores.fill(with: 0)
        let total = await Task.detached { published.reduce(0, +) }.value
        #expect(total == 3)
        #expect(published == [-1, 2, -1, 3])
        #expect(scores.values == [0, 0, 0, 0])
        #expect(offset.reads == reads)
        #expect(IndexedPropertyMap(count: 0, repeating: 0).values.isEmpty)
    }

    @Test func slotOrderMatchesTheDescriptorIndex() {
        let routes = InlineGraph(vertices: ["Park", "Island"], edges: [("Depot", "Park"), ("Park", "School")])
        let index = routes.vertexIndex()
        var hops = index.map(repeating: Int?.none)
        routes.unweightedDistances(from: "Depot", storingIn: &hops)
        #expect(hops.values == [1, nil, 0, 2])
        #expect(hops.values == index.descriptors.map(hops))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func rowMajorValuesIncludeHiddenCells() {
            let grid = GridGraph(width: 3, height: 2)
            let row = grid.filterVertices { $0.y == 1 }
            var cells = row.vertexMap(repeating: 0)
            cells[.init(x: 1, y: 1)] = 7
            cells[.init(x: 2, y: 0)] = 9
            let published = cells.values
            cells.fill(with: -1)
            #expect(published == [0, 0, 9, 0, 7, 0])
            #expect(cells.values == Array(repeating: -1, count: 6))
        }
    #endif
}
