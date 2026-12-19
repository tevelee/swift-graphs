import Graphs
import Testing

struct SplitPrefixTests {
    private final class Star: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        var pulls = 0
        var incoming = 0
        func vertices() -> [Int] { [0, 1, 2] }
        func edges() -> [Int] { [1, 2] }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            AnyIterator {
                guard vertex == 0, self.pulls < 2 else { return nil }
                self.pulls += 1
                return self.pulls
            }
        }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 2 : 0 }
        func incomingEdges(of vertex: Int) -> [Int] {
            incoming += 1
            return vertex == 0 ? [] : [vertex]
        }
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { edge }
    }

    @Test func splitRowsStopAtTheRequestedNeighbor() {
        let star = Star()
        let split = star.undirected().filterEdges { !$0.flipped }
        let graph = split.undirected()
        #expect(graph.unweightedDistance(from: 0, to: 1) == 1)
        #expect(star.pulls == 1)
        #expect(star.incoming == 0)
        #expect(split.outgoingEdges(of: 0).map(\.base) == [1, 2])
        #expect(star.pulls == 2)
        #expect(star.incoming == 1)
    }

    @Test func oppositeReadersCanAdvanceIndependently() {
        let star = Star()
        let split = star.undirected().filterEdges { $0.base == 1 || $0.flipped }
        #expect(!split.exposesBothIncidences)
        var incoming = split.incomingEdges(of: 0).makeIterator()
        var outgoing = split.outgoingEdges(of: 0).makeIterator()
        #expect(star.pulls == 0)
        #expect(incoming.next()?.base == 1)
        #expect(outgoing.next()?.base == 1)
        #expect(star.pulls == 1)
        #expect(incoming.next()?.base == 2)
        #expect(outgoing.next() == nil)
        #expect(star.incoming == 1)
    }
}

extension SplitPrefixTests {
    @Test func memoizedOppositeCanWarmAfterTheSplit() {
        let star = Star()
        let cached = star.undirected().memoized()
        let split = cached.filterEdges { $0.base == 1 || $0.flipped }
        #expect(!split.exposesBothIncidences)
        #expect(star.pulls == 0)
        #expect(cached.outgoingEdges(of: 0).map(\.base) == [1, 2])
        #expect(split.incomingEdges(of: 0).map(\.base) == [1, 2])
        #expect(star.incoming == 1)
    }

    @Test func memoizedOppositeSurvivesEvictionAfterAFilteredRead() {
        let star = Star()
        let cached = star.undirected().memoized(capacity: 1)
        let split = cached.filterEdges { $0.base == 1 || $0.flipped }
        #expect(!split.exposesBothIncidences)
        #expect(cached.outgoingEdges(of: 0).count == 2)
        #expect(split.outgoingEdges(of: 0).map(\.base) == [1])
        _ = cached.outgoingEdges(of: 1)
        #expect(split.incomingEdges(of: 0).map(\.base) == [1, 2])
        #expect(star.incoming == 2)
    }
}

extension SplitPrefixTests {
    @Test func lookupSharesThePrefixWithTraversalAndStopsAtTheFirstMatch() {
        let star = Star()
        let split = star.undirected().filterEdges { !$0.flipped }
        #expect(!split.exposesBothIncidences)
        #expect(split.edge(from: 0, to: 1)?.base == 1)
        #expect(split.edge(from: 0, to: 1)?.base == 1)
        #expect(star.pulls == 1)
        #expect(star.incoming == 0)
        #expect(split.outgoingEdges(of: 0).map(\.base) == [1, 2])
        #expect(split.edge(from: 0, to: 2)?.base == 2)
        #expect(star.pulls == 2)
        #expect(star.incoming == 1)
    }
}
