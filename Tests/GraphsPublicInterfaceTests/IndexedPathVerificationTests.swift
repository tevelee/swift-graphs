import Graphs
import Testing

struct IndexedPathVerificationTests {
    private final class Stop: Hashable {
        var hashes = 0

        static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            hashes += 1
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private struct Stops: VertexStorage {
        var listing: UniqueElements<Stop> = []
        var vertexCount: Int { listing.count }
        func vertices() -> UniqueElements<Stop> { listing }
        func contains(_ vertex: Stop) -> Bool { listing.contains(vertex) }

        mutating func addVertex() -> Stop {
            let stop = Stop()
            listing = UniqueElements(listing.elements + [stop])
            return stop
        }

        mutating func remove(vertex: Stop) {
            listing = UniqueElements(listing.filter { $0 !== vertex })
        }
    }

    @Test func aShortRouteDoesNotHashTheRestOfTheNetwork() throws {
        let stops = (0 ..< 256).map { _ in Stop() }
        var graph = AdjacencyList.with(vertices: Stops(listing: UniqueElements(stops)), edges: OrderedEdgeStorage<Stop>())
        let road = graph.addEdge(from: stops[254], to: stops[255])
        let edge = try #require(road)
        let path = try #require(GraphPath(from: stops[254], edges: [edge], in: graph))

        for stop in stops { stop.hashes = 0 }
        try path.verify(in: graph)
        #expect(stops.prefix(254).allSatisfy { $0.hashes == 0 })
    }

    @Test func aGapInTheListingCannotHideAMissingStop() throws {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let removed = graph.addVertex()
        let end = graph.addVertex()
        let road = graph.addEdge(from: start, to: end)
        let edge = try #require(road)
        let trip = try #require(GraphPath(from: start, edges: [edge], in: graph))
        let stay = try #require(GraphPath(from: removed, edges: [], in: graph))
        try stay.verify(in: graph)
        graph.remove(vertex: removed)
        try trip.verify(in: graph)
        #expect(throws: VerificationError.invalidPath) { try stay.verify(in: graph) }
    }
}
