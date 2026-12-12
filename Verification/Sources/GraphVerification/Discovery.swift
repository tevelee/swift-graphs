import VerificationEngine
import VerificationModel

extension GraphOperation {
    /// Follow-ups edit a previously interesting multigraph. Recipes and specialized layouts
    /// retain their own generators so their structural constraints continue to hold.
    var graphDiscovery: Discovery<Input> {
        let canMutate = (lane == .search || lane == .paths || lane == .relations) && profile.layout == .multigraph && profile.weights == .nonnegative
        return Discovery(classify: features, mutate: canMutate ? mutate : nil)
    }

    func features(_ graph: Input) -> Set<String> {
        var labels: Set<String> = []
        let edges = graph.edges
        let pairs = Set(edges.map { Link($0.source, $0.target) })
        if graph.count == 0 { labels.insert("empty graph") }
        if graph.count == 1 { labels.insert("one vertex") }
        if edges.isEmpty { labels.insert("no edges") }
        if pairs.count < edges.count { labels.insert("parallel edges") }
        if pairs.contains(where: { $0.from == $0.to }) { labels.insert("self-loop") }
        if pairs.contains(where: { $0.from != $0.to && pairs.contains(Link($0.to, $0.from)) }) { labels.insert("opposite edges") }
        let endpoints = Set(edges.flatMap { [$0.source, $0.target] })
        if endpoints.count < graph.count { labels.insert("isolated vertex") }
        if profile.query == .flow {
            if edges.contains(where: { $0.capacity == 0 }) { labels.insert("zero capacity") }
            if edges.contains(where: { $0.target == graph.source }) { labels.insert("edge into source") }
        }
        if lane == .paths || lane == .search || lane == .relations || profile.query == .flow {
            if edges.contains(where: { $0.weight == 0 }) { labels.insert("zero weight") }
            if edges.contains(where: { $0.weight < 0 }) { labels.insert("negative weight") }
            if pairs.count < edges.count {
                var previous: [Link: Int] = [:]
                for edge in edges {
                    let key = Link(edge.source, edge.target)
                    if let earlier = previous[key], earlier > edge.weight { labels.insert("cheaper parallel edge later") }
                    previous[key] = edge.weight
                }
            }
        }
        if let list = graph.sources ?? graph.goals {
            if list.isEmpty { labels.insert("empty query list") }
            if Set(list).count != list.count { labels.insert("repeated query vertex") }
        }
        if let h = graph.heuristic {
            if h.allSatisfy({ $0 == 0 }) { labels.insert("zero heuristic") }
            if edges.contains(where: { Double(h[$0.source]) > Double($0.weight) + Double(h[$0.target]) }) {
                labels.insert("inconsistent heuristic")
            }
        }
        if let start = graph.source, profile.query != .allPairs {
            let hops = graph.levels(from: start)
            if hops.count == 1 { labels.insert("no other vertex reachable") }
            if hops.values.contains(where: { $0 >= 3 }) { labels.insert("at least three hops") }
            if profile.parameter == .maxDepth && hops.values.contains(graph.parameter) { labels.insert("exact depth limit") }
            if profile.query == .endpoints, let end = graph.target {
                if start == end {
                    labels.insert("same endpoints")
                } else if let minimumHops = hops[end] {
                    labels.insert("reachable target")
                    if lane == .paths || profile.heuristic != .none {
                        let routes = graph.routes(from: start, to: end)
                        let costs = routes.map(graph.cost)
                        let minimum = costs.min()
                        let cheapest = routes.indices.filter { costs[$0] == minimum }
                        if cheapest.count > 1 { labels.insert("tied minimum cost") }
                        if cheapest.allSatisfy({ routes[$0].count > minimumHops }) { labels.insert("cheaper detour") }
                    }
                } else {
                    labels.insert("unreachable target")
                }
            }
        }
        return labels
    }

    private func mutate(_ parent: Input, _ rng: inout Generator) -> Input {
        var graph = parent
        guard !graph.edges.isEmpty else { return parent }
        let index = rng.draw(0 ... graph.edges.count - 1)
        var edge = graph.edges[index]
        switch rng.draw(0 ... 5) {
            case 0:
                graph.edges.remove(at: index)
            case 1:
                graph.edges[index].weight = 0
            case 2:
                graph.edges.swapAt(index, rng.draw(0 ... graph.edges.count - 1))
            case 3 where graph.count < 8 && graph.edges.count < 20:
                // Subdivide an edge into a zero-cost step and the original cost.
                graph.edges[index].target = graph.count
                graph.edges[index].weight = 0
                edge.source = graph.count
                graph.order.append(graph.count)
                graph.count += 1
                graph.edges.append(edge)
            default:
                if graph.edges.count < 20 {
                    if rng.draw(0 ... 1) == 1 { swap(&edge.source, &edge.target) }
                    graph.edges.append(edge)
                }
        }
        if let heuristic = graph.heuristic {
            // Decreasing a cost can invalidate a previously admissible estimate.
            let distances = graph.distancesToGoals(graph.goals ?? [graph.target!])
            graph.heuristic = graph.vertices.map { vertex in
                let cap = profile.heuristic == .consistent ? 18 : (vertex < heuristic.count ? heuristic[vertex] : 0)
                return min(cap, distances[vertex].map(Int.init) ?? cap)
            }
        }
        return graph
    }
}
