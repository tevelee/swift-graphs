import Graphs
import Testing

@Suite(.replaySeed)
struct ExhaustiveSinglePassTreeChecks {
    @Test(arguments: [false, true])
    func treesMatchReachability(counting: Bool) {
        // The multigraphs already include every simple graph through their size bound.
        let graphs = SmallGraphs.multi + SmallGraphs.simple.filter { $0.vertexCount == (SmallGraphs.full ? 4 : 3) }
        everyGraph(graphs, "isTree") { spec in
            let empty = spec.vertexCount == 0
            let hasTreeEdgeCount = spec.arcs.count == spec.vertexCount - 1
            let directedTree = empty || (hasTreeEdgeCount && spec.reaches.contains { $0.allSatisfy { $0 } })
            let undirectedTree = empty || (hasTreeEdgeCount && spec.weakComponents.count == 1)

            let vertices = Array(spec.vertices)
            for order in [vertices, Array(vertices.reversed()), vertices + vertices] {
                for undirected in [false, true] {
                    let expected = undirected ? undirectedTree : directedTree
                    for strategy in Strategy.allCases {
                        let graph = Input(spec, order: order, counting: counting)
                        let actual = undirected ? strategy.check(graph.undirected()) : strategy.check(graph)
                        var context: String { "\(strategy), \(order), undirected=\(undirected), counting=\(counting)" }
                        if actual != expected { return "\(context) returned \(actual), expected \(expected)" }
                        if let repeated = graph.repeated { return "\(context) reopened \(repeated)" }
                    }
                }
            }
            return nil
        }
    }

    @Test func selectedTreesMatchReachability() {
        let graphs = SmallGraphs.multi + SmallGraphs.simple.filter { $0.vertexCount == (SmallGraphs.full ? 4 : 3) }
        everyGraph(graphs, "induced isTree") { spec in
            let order = Array(spec.vertices.reversed())
            let hasTreeEdgeCount = spec.arcs.count == order.count - 1
            for undirected in [false, true] {
                let connected = undirected ? spec.weakComponents.count == 1 : spec.reaches.contains { $0.allSatisfy { $0 } }
                let expected = order.isEmpty || (hasTreeEdgeCount && connected)
                for strategy in Strategy.allCases {
                    let graph = Input(spec, order: order, counting: true)
                    let actual =
                        undirected
                        ? strategy.check(graph.undirected().induced(by: order))
                        : strategy.check(graph.induced(by: order).orderingOutgoingEdges(by: >))
                    var context: String { "\(strategy), \(order), undirected=\(undirected)" }
                    if actual != expected { return "\(context) returned \(actual), expected \(expected)" }
                    if let repeated = graph.repeated { return "\(context) reopened \(repeated)" }
                }
            }
            return nil
        }
    }

    @Test func selectedCyclesMatchReachability() {
        let graphs = SmallGraphs.multi + SmallGraphs.simple.filter { $0.vertexCount == (SmallGraphs.full ? 4 : 3) }
        everyGraph(graphs, "induced cycle") { spec in
            let expected = spec.hasDirectedCycle
            for order in [Array(spec.vertices), Array(spec.vertices.reversed())] {
                let input = Input(spec, order: order, counting: true)
                let graph = input.induced(by: order).orderingOutgoingEdges(by: >)
                var witness: Int?
                let result = graph.isCyclic(
                    using: .unionFind().observing { event in
                        if case .cycleDetected(let edge) = event { witness = edge }
                    }
                )
                if result != expected || (witness != nil) != expected {
                    return "Order \(order), expected cycle=\(expected), got \(result), edge \(String(describing: witness))"
                }
                if let witness {
                    let edge = spec.arcs[witness]
                    if !spec.reaches[edge.target][edge.source] { return "Edge \(witness) lies outside any cycle" }
                }
                if let repeated = input.repeated { return "Order \(order) reopened \(repeated)" }
            }
            return nil
        }
    }

    private enum Strategy: CaseIterable {
        case standard, dfs, bfs, singlePass

        func check<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
            switch self {
                case .standard: graph.isTree()
                case .dfs: graph.isTree(using: .dfs())
                case .bfs: graph.isTree(using: .bfs())
                case .singlePass: graph.isTree(using: .singlePass())
            }
        }
    }

    /// Each listing can be opened once. Global edge order differs from incidence order.
    private final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        enum Listing: Hashable {
            case vertices, edges
            case outgoing(Int)
            case incoming(Int)
        }

        let spec: GraphSpec
        let order: [Int]
        let counting: Bool
        var opened: Set<Listing> = []
        var repeated: Listing?

        init(_ spec: GraphSpec, order: [Int], counting: Bool) {
            self.spec = spec
            self.order = order
            self.counting = counting
        }

        private func read(_ listing: Listing, _ elements: [Int]) -> AnyIterator<Int> {
            guard opened.insert(listing).inserted else {
                repeated = listing
                return AnyIterator { nil }
            }
            return AnyIterator(elements.makeIterator())
        }

        var vertexCount: Int { counting ? Array(vertices()).count : spec.vertexCount }
        var edgeCount: Int { counting ? Array(edges()).count : spec.arcs.count }

        func vertices() -> AnyIterator<Int> { read(.vertices, order) }
        func edges() -> AnyIterator<Int> { read(.edges, Array(spec.arcs.indices.reversed())) }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            read(.outgoing(vertex), spec.arcs.indices.filter { spec.arcs[$0].source == vertex })
        }

        func incomingEdges(of vertex: Int) -> AnyIterator<Int> {
            read(.incoming(vertex), spec.arcs.indices.filter { spec.arcs[$0].target == vertex })
        }

        func inDegree(of vertex: Int) -> Int { spec.arcs.filter { $0.target == vertex }.count }
        func outDegree(of vertex: Int) -> Int { spec.arcs.filter { $0.source == vertex }.count }
        func source(of edge: Int) -> Int? { spec.arcs[edge].source }
        func destination(of edge: Int) -> Int? { spec.arcs[edge].target }
    }
}

extension ExhaustiveSinglePassTreeChecks {
    @Test func treeIndexesMatchComponentsAndReachability() {
        let graphs = SmallGraphs.multi + SmallGraphs.simple.filter { $0.vertexCount == (SmallGraphs.full ? 4 : 3) }
        everyGraph(graphs, "tree indexing") { spec in
            let components = spec.weakComponents
            let forest = spec.arcs.count == spec.vertexCount - components.count
            let directed = forest && Set(spec.arcs.map(\.target)).count == spec.arcs.count
            let tree = forest && components.count == 1
            let reachable = spec.reaches
            let vertices = Array(spec.vertices)
            for listing in [vertices, Array(vertices.reversed()), vertices + vertices] {
                let order = Array(listing.prefix(vertices.count))
                func input() -> Input { Input(spec, order: listing, counting: true) }
                let roots = order.filter { vertex in !spec.arcs.contains { $0.target == vertex } }
                let source = input()
                let result = source.rootedForest()
                guard (result != nil) == directed, source.repeated == nil else { return "directed forest, listing \(listing)" }
                if let result, Array(result.roots()) != roots { return "expected roots \(roots)" }

                let links = input()
                let unrooted = links.undirected().forest()
                guard (unrooted != nil) == forest, links.repeated == nil else { return "undirected forest, listing \(listing)" }
                if let unrooted {
                    guard Set(unrooted.trees.map { Set($0.vertices()) }) == components else { return "wrong components" }
                    for (edge, arc) in spec.arcs.enumerated() {
                        guard unrooted.edge(from: arc.source, to: arc.target)?.base == edge,
                            unrooted.edge(from: arc.target, to: arc.source)?.base == edge
                        else { return "missing orientation of edge \(edge)" }
                    }
                }
                let single = input()
                guard (single.undirected().tree() != nil) == tree, single.repeated == nil else { return "undirected tree, listing \(listing)" }
                for root in order {
                    let forward = input()
                    let expected = tree && reachable[root].allSatisfy { $0 }
                    guard (forward.rooted(at: root) != nil) == expected, forward.repeated == nil else { return "directed root \(root)" }
                    let either = input()
                    guard (either.undirected().rooted(at: root) != nil) == tree, either.repeated == nil else { return "undirected root \(root)" }
                }
            }
            return nil
        }
    }
}
