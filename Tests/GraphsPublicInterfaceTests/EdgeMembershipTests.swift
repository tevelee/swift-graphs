import Graphs
import Testing

struct EdgeMembershipTests {
    private func members<G: EdgeListGraph>(_ graph: G, of candidates: [G.EdgeDescriptor]) -> [Bool]
    where G.EdgeDescriptor: Equatable {
        candidates.map(graph.contains(edge:))
    }

    @Test func removingOneParallelServiceKeepsTheOther() {
        var trains = WeightedGraph<Int, UInt>(edges: [(0, 1, 3), (0, 1, 3)])
        let services = Array(trains.edges())
        trains.remove(edge: services[0])
        #expect(members(trains, of: services) == [false, true])
        #expect(members(trains.reversed(), of: services) == [false, true])
    }

    @Test func bothDirectionsBelongUntilAFilterSplitsThePair() throws {
        let trails = WeightedGraph<Int, UInt>(edges: [(0, 1, 2), (0, 1, 4), (1, 1, 1)]).undirected()
        let listed = Array(trails.edges())
        let back = try #require(trails.outgoingEdges(of: 1).first { $0.base == listed[0].base })
        let candidates = [listed[0], back, listed[1], listed[2]]
        #expect(members(trails, of: candidates) == [true, true, true, true])
        let selected = trails.retainingEdges([back])
        #expect(members(selected, of: candidates) == [true, true, false, false])
        let oneWay = trails.filterEdges { $0 == back }
        #expect(members(oneWay, of: candidates) == [false, true, false, false])
    }

    private final class Listing: EdgeListGraph, VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var opened = 0
        var read = 0
        func vertices() -> [Int] { [0, 1] }
        func edges() -> AnyIterator<Int> {
            opened += 1
            var iterator = (10 ... 15).makeIterator()
            return AnyIterator {
                self.read += 1
                return iterator.next()
            }
        }
        var edgeCount: Int { 6 }
    }

    @Test func aBareMethodReferenceStillChecksVertices() {
        func test<G: VertexListGraph & EdgeListGraph>(_ graph: G) -> Bool
        where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
            let contains = graph.contains
            return contains(0) && !contains(10)
        }
        let graph = Listing()
        #expect(test(graph))
        #expect(graph.opened == 0)
        #expect(graph.contains(edge: 11))
        #expect(graph.opened == 1 && graph.read == 2)
    }

    @Test func cancellationInAComparisonDiscardsTheMatch() async throws {
        struct Ticket: Equatable {
            static func == (lhs: Self, rhs: Self) -> Bool {
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
        }
        struct Tickets: EdgeListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Ticket
            func edges() -> [Ticket] { [Ticket()] }
        }
        try await Task {
            let graph = Tickets()
            let checked = try graph.withTaskCancellation { $0 }
            #expect(!checked.contains(edge: Ticket()))
            #expect(Task.isCancelled)
            #expect(graph.contains(edge: Ticket()))
        }.value
    }
}
