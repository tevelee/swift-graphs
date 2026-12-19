import Graphs
import Testing

struct TreeIndexInputTests {
    private final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let arcs: [(Int, Int)]
        let listing: [Int]
        var listings = 0
        var rows: [Int] = []
        var incoming: [Int] = []
        var scans = 0
        var cancelAt: Int?

        init(_ listing: [Int], _ arcs: [(Int, Int)]) {
            self.listing = listing
            self.arcs = arcs
        }

        func vertices() -> [Int] {
            listings += 1
            return listings == 1 ? listing : []
        }

        func edges() -> [Int] {
            scans += 1
            return scans == 1 ? Array(arcs.indices) : []
        }

        func outgoingEdges(of vertex: Int) -> [Int] {
            defer {
                rows.append(vertex)
                if rows.count == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
            }
            return rows.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            defer { incoming.append(vertex) }
            return incoming.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].1 == vertex }
        }

        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }
    }

    @Test func directedRootCanComeLastWithoutRecounting() throws {
        let input = Input([0, 1, 2, 3], [(3, 1), (3, 0), (1, 2)])
        let tree = try #require(input.rooted(at: 3))
        #expect(Array(tree.vertices()) == [3, 1, 2, 0])
        #expect(Array(tree.edges()) == [0, 2, 1])
        #expect(input.listings == 1)
        #expect(input.rows == [3, 1, 2, 0])
    }

    @Test func directedForestKeepsRootOrderAndIsolates() throws {
        let input = Input([0, 1, 4, 3, 2], [(3, 0), (2, 1)])
        let forest = try #require(input.rootedForest())
        #expect(Array(forest.roots()) == [4, 3, 2])
        #expect(forest.parent(of: 0) == 3)
        #expect(forest.parent(of: 1) == 2)
        #expect(input.listings == 1)
        #expect(input.rows.sorted() == [0, 1, 2, 3, 4])
    }

    @Test(arguments: [false, true])
    func reversePathsUseTheOriginalIncidences(forest: Bool) throws {
        let input = Input([2, 1, 0], [(0, 1), (2, 1)])
        let graph = input.undirected()
        let tree = try #require(forest ? graph.forest()?.tree(containing: 0) : graph.tree())
        #expect(Array(tree.vertices()) == [2, 1, 0])
        #expect(tree.path(from: 0, to: 2)?.edges.map(\.base) == [0, 1])
        #expect(tree.path(from: 0, to: 2)?.edges.map(\.flipped) == [false, true])
        #expect(tree.path(from: 2, to: 0)?.edges.map(\.flipped) == [false, true])
        #expect(input.listings == 1)
        #expect(input.rows.sorted() == [0, 1, 2])
        #expect(input.incoming.sorted() == [0, 1, 2])
    }

    @Test(arguments: [false, true])
    func inducedListingDoesNotConsumeTraversal(forest: Bool) throws {
        let input = Input([0, 1, 2], [(2, 0), (0, 1)])
        let graph = input.induced(by: [0, 1, 2])
        let tree = try #require(forest ? graph.rootedForest()?.tree(containing: 0) : graph.rooted(at: 2))
        #expect(Array(tree.vertices()) == [2, 0, 1])
        #expect(input.rows.sorted() == [0, 1, 2])
    }
}

extension TreeIndexInputTests {
    @Test(arguments: [false, true])
    func selectedPairsRemainAvailableAfterCheckingSymmetry(split: Bool) throws {
        let input = Input([0, 1, 2], [(0, 1), (1, 2)])
        let selected = input.undirected().filterEdges { !split || !$0.flipped }.induced(by: [0, 1, 2])
        let forest = try #require(selected.rootedForest())
        #expect(forest.parent(of: 1) == 0)
        #expect(forest.parent(of: 2) == 1)
        #expect(input.rows.sorted() == [0, 1, 2])
        #expect(input.incoming.sorted() == [0, 1, 2])
    }
}

extension TreeIndexInputTests {
    enum Query: CaseIterable, Sendable { case rooted, rootedForest, tree, forest }

    @Test(arguments: Query.allCases, 1 ... 3)
    func interruptedIndexStopsAtTheCancellingRow(query: Query, stop: Int) async {
        await Task {
            let input = Input([0, 1, 2], [(0, 1), (1, 2)])
            input.cancelAt = stop
            let result: Void? = try? input.withTaskCancellation { graph in
                switch query {
                    case .rooted: #expect(graph.rooted(at: 0) == nil)
                    case .rootedForest: #expect(graph.rootedForest() == nil)
                    case .tree: #expect(graph.undirected().tree() == nil)
                    case .forest: #expect(graph.undirected().forest() == nil)
                }
            }
            #expect(result == nil)
            #expect(input.rows == Array(0 ..< stop))
        }.value
    }
}

extension TreeIndexInputTests {
    private final class Links: UndirectedIncidenceGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>
        var listings = 0
        var rows: [Int] = []

        var vertexCount: Int { 3 }
        func vertices() -> AnyIterator<Int> {
            listings += 1
            return AnyIterator((0 ..< (listings == 1 ? 3 : 0)).makeIterator())
        }

        func edges() -> [EdgeDescriptor] { [.init(source: 0, destination: 1), .init(source: 1, destination: 2)] }
        func edgeIdentity(of edge: EdgeDescriptor) -> Int { min(edge.source, edge.destination) }
        func source(of edge: EdgeDescriptor) -> Int? { edge.source }
        func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
        func outgoingEdges(of vertex: Int) -> [EdgeDescriptor] {
            defer { rows.append(vertex) }
            guard !rows.contains(vertex) else { return [] }
            return (0 ..< 3).filter { abs($0 - vertex) == 1 }.map { .init(source: vertex, destination: $0) }
        }
    }

    @Test(arguments: [false, true])
    func rootValidationSharesTheSymmetryScan(split: Bool) throws {
        let input = Links()
        let selected = input.filterEdges { !split || $0.source < $0.destination }
        let tree = try #require(selected.rooted(at: 0))
        #expect(Array(tree.vertices()) == [0, 1, 2])
        #expect(input.listings == 1)
        #expect(input.rows.sorted() == [0, 1, 2])
    }
}
