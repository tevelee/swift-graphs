#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct CutWitnessProperties {
        private final class Input: IncidenceGraph, VertexListGraph {
            let spec: GraphSpec
            let roots: AnyIterator<Int>
            var read: Set<Int> = []

            init(_ spec: GraphSpec) {
                self.spec = spec
                roots = AnyIterator(spec.vertices.makeIterator())
            }

            var vertexCount: Int { spec.vertexCount }
            func vertices() -> AnyIterator<Int> { roots }
            func outgoingEdges(of v: Int) -> [Int] {
                guard read.insert(v).inserted else { return [] }
                return spec.arcs.indices.filter { spec.arcs[$0].source == v }
            }

            func source(of edge: Int) -> Int? { spec.arcs[edge].source }
            func destination(of edge: Int) -> Int? { spec.arcs[edge].target }
        }

        @Test func pairedBridgesMatchDeletionOnSinglePassInputs() {
            everyGraph(SmallGraphs.simple + SmallGraphs.multi, "paired bridges") { spec in
                func endpoints(_ arc: Arc) -> SimpleEdge<Int> {
                    SimpleEdge(source: min(arc.source, arc.target), destination: max(arc.source, arc.target))
                }

                // Deleting an endpoint pair models deleting one link only when there
                // is at most one arc each way. Otherwise a parallel link survives.
                let components = spec.weakComponents.count
                var expected: Set<SimpleEdge<Int>> = []
                for (pair, arcs) in Dictionary(grouping: spec.arcs, by: endpoints) {
                    guard Set(arcs.map(\.source)).count == arcs.count else { continue }
                    var removed = spec
                    removed.arcs.removeAll { endpoints($0) == pair }
                    if removed.weakComponents.count > components { expected.insert(pair) }
                }

                let result = Input(spec).articulationPoints()
                let actual = result.bridges.map { endpoints(spec.arcs[$0]) }
                guard actual.count == expected.count, Set(actual) == expected else {
                    return "expected \(expected), found \(actual)"
                }
                return nil
            }
        }
    }
#endif
