#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ComponentOrderProperties {
        // List vertices in descending order so that the first member encountered
        // need not be the smallest descriptor or the root of a disjoint set.
        private struct Input: VertexListGraph, BidirectionalGraph {
            let spec: GraphSpec
            var vertexCount: Int { spec.vertexCount }
            func vertices() -> [Int] { Array(spec.vertices.reversed()) }
            func outgoingEdges(of v: Int) -> [Int] { spec.arcs.indices.filter { spec.arcs[$0].source == v } }
            func incomingEdges(of v: Int) -> [Int] { spec.arcs.indices.filter { spec.arcs[$0].target == v } }
            func source(of edge: Int) -> Int? { spec.arcs[edge].source }
            func destination(of edge: Int) -> Int? { spec.arcs[edge].target }
        }

        private func outgoingLabels<G: VertexListGraph & IncidenceGraph>(_ graph: G, into labels: inout IndexedPropertyMap<Int, Int?>) -> Int
        where G.VertexDescriptor == Int {
            graph.labelWeaklyConnectedComponents(storingIn: &labels)
        }

        @Test func weakLabelsFollowFirstListedMembers() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "Weak labels") { spec in
                let graph = Input(spec: spec)
                let reverse = spec.arcs.map { Arc(source: $0.target, target: $0.source, weight: 1) }
                let reachable = GraphSpec(vertexCount: spec.vertexCount, arcs: spec.arcs + reverse).reaches
                var groups: [Set<Int>] = []
                for vertex in graph.vertices() {
                    let group = Set(spec.vertices.filter { reachable[vertex][$0] })
                    if !groups.contains(group) { groups.append(group) }
                }
                for bidirectional in [false, true] {
                    var labels = IndexedPropertyMap(count: graph.vertexCount + 1, repeating: Int?.some(99))
                    let count = bidirectional ? graph.labelWeaklyConnectedComponents(storingIn: &labels) : outgoingLabels(graph, into: &labels)
                    guard count == groups.count, labels[graph.vertexCount] == 99 else {
                        return "bidirectional \(bidirectional), count \(count), sentinel \(String(describing: labels[graph.vertexCount]))"
                    }
                    for (index, group) in groups.enumerated() {
                        for vertex in group where labels[vertex] != index {
                            return "bidirectional \(bidirectional), vertex \(vertex) expected \(index), got \(String(describing: labels[vertex]))"
                        }
                    }
                }
                let streamed = Array(graph.weakComponentSequence())
                guard streamed.flatMap({ $0 }).sorted() == Array(spec.vertices), Set(streamed.map(Set.init)) == Set(groups) else {
                    return "streamed \(streamed), expected \(groups)"
                }
                return nil
            }
        }

        @Test func strongComponentsFinishAfterTheirSuccessors() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "Strong component order") { spec in
                let groups = Array(Input(spec: spec).strongComponentSequence())
                let expected = spec.strongComponents
                guard groups.flatMap({ $0 }).sorted() == Array(spec.vertices), Set(groups.map(Set.init)) == expected else {
                    return "streamed \(groups), expected \(expected)"
                }
                for arc in spec.arcs {
                    guard let source = groups.firstIndex(where: { $0.contains(arc.source) }),
                        let target = groups.firstIndex(where: { $0.contains(arc.target) }), target <= source
                    else { return "edge \(arc.source) → \(arc.target) violates reverse topological order in \(groups)" }
                }
                return nil
            }
        }
    }
#endif
