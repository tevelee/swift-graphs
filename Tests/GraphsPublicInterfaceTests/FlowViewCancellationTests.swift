import Graphs
import Testing

struct FlowViewCancellationTests {
    enum Stop: CaseIterable, Sendable {
        case before, vertices, vertex, edges, edge, source, destination, end
    }

    private final class Input: VertexListGraph, EdgeListGraph, IncidenceGraph {
        let stop: Stop
        var reads: [Stop] = []
        init(stop: Stop) { self.stop = stop }

        func read(_ point: Stop) {
            reads.append(point)
            if point == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }

        var vertexCount: Int { 3 }
        func vertices() -> AnyIterator<Int> {
            read(.vertices)
            var cursor = (0 ..< 3).makeIterator()
            return AnyIterator {
                let v = cursor.next()
                if v == 1 { self.read(.vertex) }
                return v
            }
        }

        var edgeCount: Int { 2 }
        func edges() -> AnyIterator<Int> {
            read(.edges)
            var cursor = (0 ..< 2).makeIterator()
            return AnyIterator {
                let edge = cursor.next()
                if edge == 1 { self.read(.edge) }
                if edge == nil { self.read(.end) }
                return edge
            }
        }

        func outgoingEdges(of v: Int) -> [Int] { v < 2 ? [v] : [] }
        func source(of edge: Int) -> Int? {
            read(.source)
            return edge
        }
        func destination(of edge: Int) -> Int? {
            read(.destination)
            return edge + 1
        }
    }

    private final class Edge: Hashable {
        var onHash: (() -> Void)?
        var endpoints = 0

        static func == (lhs: Edge, rhs: Edge) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            onHash?()
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private struct Pipe: VertexListGraph, EdgeListGraph, IncidenceGraph {
        let edge = Edge()
        func vertices() -> [Int] { [0, 1] }
        func edges() -> [Edge] { [edge] }
        func outgoingEdges(of vertex: Int) -> [Edge] { vertex == 0 ? [edge] : [] }
        func source(of edge: Edge) -> Int? {
            edge.endpoints += 1
            return 0
        }
        func destination(of edge: Edge) -> Int? {
            edge.endpoints += 1
            return 1
        }
    }

    @Test(arguments: [0, 2])
    func cancellingAnEdgeHashStopsBeforeTheNextResidualRead(_ endpoints: Int) async {
        await Task {
            let input = Pipe()
            let edge = input.edge
            let flow = MaximumFlowResult(
                flowValue: 1,
                edgeFlows: [edge: 1],
                residualCapacities: [edge: 0],
                cutEdges: [edge],
                sourceSideVertices: Set([0]),
                sinkSideVertices: Set([1])
            )
            var lateHashes = 0
            edge.onHash = {
                if Task.isCancelled { lateHashes += 1 }
                if edge.endpoints == endpoints { withUnsafeCurrentTask { $0?.cancel() } }
            }
            defer { edge.onHash = nil }
            try? input.withTaskCancellation { graph in
                let residual = flow.residualGraph(in: graph)
                #expect(residual.vertexCount == 0 && residual.edgeCount == 0)
            }
            #expect(Task.isCancelled)
            #expect(edge.endpoints == endpoints)
            #expect(lateHashes == 0)
        }.value
    }

    private static let flow = MaximumFlowResult(
        flowValue: 1,
        edgeFlows: [0: 1, 1: 1],
        residualCapacities: [0: 0, 1: 0],
        cutEdges: [0],
        sourceSideVertices: Set([0]),
        sinkSideVertices: Set([1, 2])
    )

    @Test(arguments: Stop.allCases)
    func interruptedResidualGraphKeepsNoVerticesOrArcs(_ stop: Stop) async {
        await Task {
            let input = Input(stop: stop)
            let count = try? input.withTaskCancellation { graph in
                input.read(.before)
                let result = Self.flow.residualGraph(in: graph)
                #expect(result.vertexCount == 0)
                #expect(result.edgeCount == 0)
                return result.edgeCount
            }
            #expect(count == nil)
            #expect(input.reads.last == stop)
        }.value
    }

    @Test(arguments: [Stop.before, .edges, .edge, .end])
    func interruptedSaturationScanKeepsNoPrefix(_ stop: Stop) async {
        await Task {
            let input = Input(stop: stop)
            let edges = try? input.withTaskCancellation { graph in
                input.read(.before)
                let result = Self.flow.saturatedEdges(in: graph)
                #expect(result.isEmpty)
                return result
            }
            #expect(edges == nil)
            #expect(input.reads.last == stop)
        }.value
    }

    @Test func ordinaryGraphsStillReturnCompleteResultsInACancelledTask() async {
        await Task {
            let input = Input(stop: .before)
            input.read(.before)
            let residual = Self.flow.residualGraph(in: input)
            #expect(residual.vertexCount == 3 && residual.edgeCount == 2)
            #expect(Self.flow.saturatedEdges(in: input) == [0, 1])
        }.value
    }
}

@Test func cancelledSavedFlowStopsBeforeReadingAnotherEndpoint() async {
    final class Pipes: IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var reads = 0
        func source(of edge: Int) -> Int? {
            reads += 1
            withUnsafeCurrentTask { $0?.cancel() }
            return edge
        }
        func destination(of edge: Int) -> Int? {
            reads += 1
            return edge + 1
        }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex < 2 ? [vertex] : [] }
    }
    await Task {
        let input = Pipes()
        let flow = MaximumFlowResult(
            flowValue: 1,
            edgeFlows: [0: 1, 1: 1],
            residualCapacities: [0: 0, 1: 0],
            cutEdges: [0],
            sourceSideVertices: [0],
            sinkSideVertices: [1, 2]
        )
        let count = try? input.withTaskCancellation { graph in
            let residual = flow.residualGraph(in: graph)
            #expect(residual.vertexCount == 0 && residual.edgeCount == 0)
            return residual.edgeCount
        }
        #expect(count == nil)
        #expect(input.reads == 1)
    }.value
}
