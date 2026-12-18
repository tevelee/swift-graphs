import Graphs
import Testing

struct DAGOperationCountTests {
    // All these fixtures use vertex IDs in topological order, including the disconnected chain.
    private static let families: [GraphFamily] = [.star, .chain, .parallel, .diamonds, .disconnected]

    private final class Ordered: TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let base: CountedGraph
        var visits: [Int] = []

        init(_ base: CountedGraph) { self.base = base }

        var topologicalOrder: LazyMapCollection<Range<Int>, Int> {
            base.adjacency.indices.lazy.map { vertex in
                self.visits.append(vertex)
                return vertex
            }
        }

        var vertexCount: Int { base.vertexCount }
        func vertices() -> CountedSequence<Int> { base.vertices() }
        func outgoingEdges(of vertex: Int) -> CountedSequence<Int> { base.outgoingEdges(of: vertex) }
        func outDegree(of vertex: Int) -> Int { base.outDegree(of: vertex) }
        func source(of edge: Int) -> Int? { base.source(of: edge) }
        func destination(of edge: Int) -> Int? { base.destination(of: edge) }

        func checkPass(rows: Range<Int>, seeded: Bool = false) {
            let order = Array(base.adjacency.indices)
            #expect(visits == (seeded ? order + order : order))
            #expect(base.localOnly)
            #expect(base.rows == Array(rows))
            #expect(base.degrees.isEmpty)
            let once = base.sequences.allSatisfy(\.consumedOnce)
            #expect(once)
            #expect(base.destinations == rows.flatMap { base.adjacency[$0] })
        }
    }

    @Test(arguments: families, [1, 8, 16])
    func propagationUsesOneUpdatePerIncidence(_ family: GraphFamily, size: Int) {
        let graph = Ordered(family.make(size: size).graph)
        let vertices = graph.base.adjacency.indices
        var labels = CountedMap(0)
        var extended: [Int] = []
        var merges = 0
        let complete = graph.propagate(
            storingIn: &labels,
            along: { depth, edge in
                extended.append(edge)
                return depth + 1
            },
            combining: { current, candidate in
                merges += 1
                return max(current, candidate)
            }
        )
        #expect(complete)
        graph.checkPass(rows: vertices)
        #expect(extended == graph.base.destinations)
        #expect(merges == graph.base.arcs.count)
        #expect(labels.reads.count == vertices.count + merges)
        #expect(labels.writes == extended.map { graph.base.arcs[$0].1 })

        let other = Ordered(family.make(size: size).graph)
        var seeds: [Int] = []
        let depths = other.propagated(
            initial: { vertex in
                seeds.append(vertex)
                return 0
            },
            along: { depth, _ in depth + 1 },
            combining: max
        )
        other.checkPass(rows: vertices, seeded: true)
        #expect(seeds == Array(vertices))
        #expect(depths == Dictionary(uniqueKeysWithValues: vertices.map { ($0, labels.values[$0] ?? 0) }))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test(arguments: families, [1, 8, 16])
        func sourceQueriesSkipUnreachableRows(_ family: GraphFamily, size: Int) {
            let (base, reached) = family.make(size: size)
            let graph = Ordered(base)
            let counts = graph.pathCounts(from: 0)
            #expect(counts?.count == base.adjacency.count)
            graph.checkPass(rows: reached)

            let other = Ordered(family.make(size: size).graph)
            var costs: [Int] = []
            let distances = other.shortestDistances(
                from: 0,
                weight: .init { edge, _ in
                    costs.append(edge)
                    return -1
                }
            )
            #expect(distances?.count == reached.count)
            other.checkPass(rows: reached)
            #expect(costs == other.base.destinations)
        }
    #endif
}
