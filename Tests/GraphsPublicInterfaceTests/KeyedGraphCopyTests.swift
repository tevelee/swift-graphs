import Graphs
import Testing

struct KeyedGraphCopyTests {
    @Test func selectionKeepsIsolatesOptionalValuesAndParallelEdges() throws {
        var stops = KeyedGraph<String, String?, UInt?>()
        stops["A"] = "Depot"
        stops["B"] = .some(nil)
        stops["C"] = "Island"
        stops["D"] = "Outside"
        stops.addEdge(from: "A", to: "B", value: 7)
        stops.addEdge(from: "A", to: "D", value: 1)
        stops.addEdge(from: "A", to: "B", value: nil)
        stops.addEdge(from: "B", to: "B", value: 3)

        let view = stops.induced(by: ["C", "B", "A"]).reversed()
        var copy = KeyedGraph(copying: view)
        #expect(Array(copy.vertices()) == ["C", "B", "A"])
        #expect(copy["B"] == .some(nil))
        #expect(copy["C"] == "Island")
        #expect(copy["D"] == nil)
        #expect(copy.outgoingEdges(of: "B").map { copy[$0] } == [7, nil, 3])
        #expect(copy[from: "B", to: "B"] == .some(3))
        #expect(copy.edgeCount == 3)

        copy["A"] = "Renamed"
        let first = try #require(copy.edge(from: "B", to: "A"))
        copy[first] = 9
        #expect(stops["A"] == "Depot")
        #expect(stops[from: "A", to: "B"] == .some(7))

        let weights = KeyedGraph(view)
        let _: WeightedGraph<String, UInt?> = weights
        #expect(weights[from: "B", to: "A"] == .some(7))
    }

    @Test func projectedValuesOutliveTheirSource() async {
        weak var source: Records?
        let copy: KeyedGraph<Int, String, Int>
        do {
            let input = Records()
            source = input
            copy = KeyedGraph(input, vertexValue: { "Stop " + input.storedValue(of: $0) }, weight: .value { $0 * 2 })
            #expect(input.listings == 1)
            #expect(input.values == [2, 0, 1])
            #expect(input.rows == [2, 0, 1])
            #expect(input.edgeReads == 2)
        }

        #expect(source == nil)
        let names = await Task.detached {
            copy.vertices().map(copy.storedValue(of:))
        }.value
        #expect(names == ["Stop 2", "Stop 0", "Stop 1"])
        #expect(copy[from: 0, to: 1] == 20)
        #expect(copy[from: 1, to: 0] == 22)
    }

    @Test func projectingAReferenceKeepsItsIdentity() {
        let local = Records()
        let input = InlineGraph(edges: [(0, 1)])
        let copy = KeyedGraph(input, vertexValue: { _ in local }, weight: .unit)
        #expect(copy[0] === local)
        #expect(copy[1] === local)
    }

    @Test func readsEachDistinctVertexAndItsRowOnce() {
        let input = Records()
        let copy = KeyedGraph(copying: input)
        #expect(Array(copy.vertices()) == [2, 0, 1])
        #expect(input.listings == 1)
        #expect(input.values == [2, 0, 1])
        #expect(input.rows == [2, 0, 1])
        #expect(input.edgeReads == 2)
        #expect(copy[2] == "2")
        #expect(copy[from: 0, to: 1] == 10)
        #expect(copy[from: 1, to: 0] == 11)
        #expect(copy.edgeCount == 2)
    }

    @Test func copyingStopsBeforeAnInterruptedVertexValue() async throws {
        try await Task {
            let input = Records()
            input.cancelAtVertex = 0
            let view = try input.withTaskCancellation { $0 }
            let copy = KeyedGraph(copying: view)
            #expect(input.values == [2, 0])
            #expect(input.rows.isEmpty)
            #expect(Array(copy.vertices()) == [2])
            #expect(copy[2] == "2")
            #expect(copy.edgeCount == 0)
        }.value
    }

    @Test func copyingStopsBeforeAnInterruptedEdgeValue() async throws {
        try await Task {
            let input = Records()
            input.cancelAtEdge = 2
            let view = try input.withTaskCancellation { $0 }
            let copy = KeyedGraph(copying: view)
            #expect(input.edgeReads == 2)
            #expect(copy[from: 0, to: 1] == 10)
            #expect(copy.edgeCount == 1)
        }.value
    }

    @Test(arguments: [false, true])
    func cancellingAWeightTransformOnlyStopsAnOptedInCopy(cancellable: Bool) async throws {
        try await Task {
            let graph = WeightedGraph(edges: [(0, 1, 1), (0, 1, 2), (0, 1, 3)])
            func weight(_ value: Int) -> Int? {
                if value == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return value == 1 ? nil : value
            }
            let copy: WeightedGraph<Int, Int?>
            if cancellable {
                let view = try graph.withTaskCancellation { $0 }
                copy = WeightedGraph(view, weight: .value(weight))
            } else {
                copy = WeightedGraph(graph, weight: .value(weight))
            }
            #expect(copy.vertexCount == 2)
            #expect(copy.edges().map { copy[$0] } == (cancellable ? [nil] : [nil, 2, 3]))
        }.value
    }

    private final class Records: VertexListGraph, IncidenceGraph, VertexValuedGraph, EdgeValuedGraph {
        typealias VertexDescriptor = Int
        struct EdgeDescriptor {
            let from: Int
            let to: Int?
        }

        var listings = 0
        var rows: [Int] = []
        var values: [Int] = []
        var edgeReads = 0
        var cancelAtVertex: Int?
        var cancelAtEdge: Int?

        var vertexCount: Int { 3 }
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator([2, 0, 0, 1].makeIterator())
        }
        func storedValue(of vertex: Int) -> String {
            values.append(vertex)
            if vertex == cancelAtVertex { withUnsafeCurrentTask { $0?.cancel() } }
            return String(vertex)
        }
        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
            rows.append(vertex)
            return [.init(from: vertex, to: vertex == 2 ? nil : 1 - vertex)]
        }
        func source(of edge: EdgeDescriptor) -> Int? { edge.from }
        func destination(of edge: EdgeDescriptor) -> Int? { edge.to }
        subscript(edge: EdgeDescriptor) -> Int {
            edgeReads += 1
            if edgeReads == cancelAtEdge { withUnsafeCurrentTask { $0?.cancel() } }
            return edge.from + 10
        }
    }
}
