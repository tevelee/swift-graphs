import Graphs
import Testing

struct SelectionCancellationTests {
    private typealias Edge = SimpleEdge<Int>

    // A two-road star. Every client callback can request cancellation.
    private final class Roads: VertexListGraph, UndirectedIncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Edge
        var calls: [String] = []
        var stop: String?

        func record(_ call: String) {
            calls.append(call)
            if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }

        func vertices() -> [Int] {
            record("vertices")
            return [0, 1, 2]
        }

        func outgoingEdges(of vertex: Int) -> [Edge] {
            record("row")
            return (vertex == 0 ? [1, 2] : [0]).map { Edge(source: vertex, destination: $0) }
        }

        func source(of edge: Edge) -> Int? {
            record("source")
            return edge.source
        }

        func destination(of edge: Edge) -> Int? {
            record("destination")
            return edge.destination
        }

        func edgeIdentity(of edge: Edge) -> Int {
            record("identity")
            return max(edge.source, edge.destination)
        }

        var exposesBothIncidences: Bool {
            record("symmetry")
            return true
        }

        func input<T>(_ values: [T]) -> AnySequence<T> {
            AnySequence {
                self.record("iterator")
                return values.lazy.map { value in
                    self.record("next")
                    return value
                }.makeIterator()
            }
        }
    }

    // Exercise the overload available when only the edge identity is hashable.
    private static func retain<G: UndirectedIncidenceGraph>(_ graph: G, _ edges: some Sequence<G.EdgeDescriptor>)
    where G.VertexDescriptor: Hashable {
        _ = graph.retainingEdges(edges)
    }

    @Test func inducingByIdentityReusesResolvedEndpoints() {
        func induce<G: UndirectedIncidenceGraph>(_ graph: G, _ edges: some Sequence<G.EdgeDescriptor>)
        where G.VertexDescriptor: Hashable {
            _ = graph.induced(byEdges: edges)
        }
        let roads = Roads()
        let edges = roads.input([Edge(source: 1, destination: 0), Edge(source: 0, destination: 2)])
        induce(roads, edges)
        #expect(roads.calls.filter { $0 == "iterator" }.count == 1)
        #expect(roads.calls.filter { $0 == "source" }.count == 2)
        #expect(roads.calls.filter { $0 == "destination" }.count == 2)
    }

    @Test func cancelledSelectionsNeverOpenTheirInputs() async {
        await Task {
            let roads = Roads()
            let edges = roads.input([Edge(source: 0, destination: 1)])
            _ = try? roads.withTaskCancellation { graph in
                withUnsafeCurrentTask { $0?.cancel() }
                _ = graph.induced(by: roads.input([0]))
                _ = graph.induced(byEdges: edges)
                _ = graph.retainingEdges(edges)
                Self.retain(graph, edges)
            }
            #expect(roads.calls.isEmpty)
        }.value
    }

    @Test(arguments: ["iterator", "next", "source", "destination", "symmetry", "identity", "row"])
    func edgeSelectionStopsAtTheCancellingCallback(stop: String) async {
        await Task {
            let roads = Roads()
            roads.stop = stop
            let edges = roads.input([Edge(source: 0, destination: 1), Edge(source: 0, destination: 2)])
            do {
                try roads.withTaskCancellation { graph in
                    _ = graph.induced(byEdges: edges)
                }
                Issue.record("Expected CancellationError")
            } catch {
                #expect(error is CancellationError)
            }
            #expect(roads.calls.last == stop)
            #expect(roads.calls.filter { $0 == stop }.count == 1)
        }.value
    }

    @Test(arguments: ["source", "destination"])
    func interruptedEndpointChecksDiscardBothVertices(stop: String) async {
        await Task {
            let roads = Roads()
            let edge = Edge(source: 0, destination: 1)
            _ = try? roads.withTaskCancellation { graph in
                let selected = graph.induced(by: [0, 1])
                roads.calls.removeAll()
                roads.stop = stop
                #expect(selected.destination(of: edge) == nil)
                #expect(selected.source(of: edge) == nil)
            }
            #expect(roads.calls == (stop == "source" ? ["source"] : ["source", "destination"]))
        }.value
    }

    private final class Candidate: Hashable {
        var interrupt = false
        var lateHashes = 0

        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(ObjectIdentifier(self))
        }

        static func == (lhs: Candidate, rhs: Candidate) -> Bool { lhs === rhs }
    }

    private struct Listing: VertexListGraph, IncidenceGraph {
        typealias VertexDescriptor = Candidate
        typealias EdgeDescriptor = Int
        let listed: [Candidate]
        let cancelOnOpen: Bool
        let onEnd: () -> Void
        var vertexCount: Int { listed.count }

        func vertices() -> AnySequence<Candidate> {
            if cancelOnOpen { withUnsafeCurrentTask { $0?.cancel() } }
            return AnySequence {
                var iterator = listed.makeIterator()
                return AnyIterator<Candidate> {
                    if let vertex = iterator.next() { return vertex }
                    onEnd()
                    return nil
                }
            }
        }

        func outgoingEdges(of vertex: Candidate) -> [Int] { [] }
        func source(of edge: Int) -> Candidate? { nil }
        func destination(of edge: Int) -> Candidate? { nil }
    }

    @Test(arguments: [true, false])
    func vertexIntersectionStopsHashingCandidates(cancelOnOpen: Bool) async {
        await Task {
            let candidates = (0 ..< 256).map { _ in Candidate() }
            let graph = Listing(listed: Array(candidates.prefix(128)), cancelOnOpen: cancelOnOpen) {
                // Interrupt the first hash while restoring the input order.
                for vertex in candidates { vertex.interrupt = true }
            }
            _ = try? graph.withTaskCancellation { $0.induced(by: candidates) }
            if cancelOnOpen { #expect(Task.isCancelled) }
            #expect(candidates.allSatisfy { $0.lateHashes == 0 })
        }.value
    }

    @Test func repeatedVerticesCountOnceWhenIntersectingInInputOrder() throws {
        let a = Candidate()
        let b = Candidate()
        let absent = Candidate()
        var ends = 0
        let graph = Listing(listed: [b, b, b, a], cancelOnOpen: false) { ends += 1 }
        try graph.withTaskCancellation { view in
            #expect(view.induced(by: [a, b, a]).vertices() == [a, b])
            #expect(ends == 0)
            #expect(view.induced(by: [a, absent, b]).vertices() == [a, b])
            #expect(ends == 1)
        }
    }

    @Test func vertexSelectionSkipsIntersectionWhenTheInputCancels() async {
        await Task {
            let roads = Roads()
            var reads = 0
            let input = [0, 1, 2].lazy.map { vertex in
                reads += 1
                if reads == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
            _ = try? roads.withTaskCancellation { $0.induced(by: input) }
            #expect(reads == 2)
            #expect(roads.calls.isEmpty)
        }.value
    }

    @Test(arguments: ["next", "source", "identity"])
    func identitySelectionStopsAtTheCancellingCallback(stop: String) async {
        await Task {
            let roads = Roads()
            roads.stop = stop
            let edges = roads.input([Edge(source: 0, destination: 1)])
            _ = try? roads.withTaskCancellation { Self.retain($0, edges) }
            #expect(roads.calls.last == stop)
            #expect(roads.calls.filter { $0 == stop }.count == 1)
            if stop == "source" { #expect(!roads.calls.contains("identity")) }
        }.value
    }

    @Test func ordinarySelectionsRemainSinglePassInACancelledTask() async {
        await Task {
            let roads = Roads()
            withUnsafeCurrentTask { $0?.cancel() }
            let vertices = roads.induced(by: roads.input([2, 0, 2]))
            #expect(vertices.vertices() == [2, 0])
            let edges = roads.input([Edge(source: 2, destination: 0), Edge(source: 0, destination: 1)])
            let selected = roads.induced(byEdges: edges)
            #expect(selected.vertices() == [2, 0, 1])
            #expect(selected.outDegree(of: 0) == 2)
            #expect(roads.calls.filter { $0 == "iterator" }.count == 2)
            #expect(roads.calls.filter { $0 == "next" }.count == 5)
        }.value
    }
}
