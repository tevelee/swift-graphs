#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    @Test func priorityIncludesNewlyReadyVertices() {
        let graph = InlineGraph(edges: [(1, 2), (4, 5), (2, 3), (1, 2)])
        let result = graph.topologicalSort(using: .kahn().prioritizing(by: <))
        #expect(result.sortedVertices == [1, 2, 3, 4, 5])
        #expect(result.generations(in: graph) == [[1, 4], [2, 5], [3]])
        let fifo = graph.topologicalSort(using: .kahn().prioritizing { _, _ in false })
        #expect(fifo == graph.topologicalSort(using: .kahn()))
        let loop = InlineGraph(edges: [(0, 1), (1, 0), (2, 1)])
        let cycle = loop.topologicalSort(using: .kahn().prioritizing(by: >))
        #expect(cycle.hasCycle && Set(cycle.cycleVertices) == [0, 1])
    }

    @Test func priorityChoosesTheSmallestReadyVertexAcrossEdgeSubsets() {
        let edges = [(3, 1), (3, 2), (3, 0), (1, 2), (1, 0), (2, 0)]
        for mask in 0 ..< 64 {
            let selected = edges.enumerated().compactMap { i, edge in mask & (1 << i) == 0 ? nil : edge }
            let vertices = [3, 1, 2, 0]
            let graph = InlineGraph(vertices: vertices) { vertex in selected.filter { $0.0 == vertex }.map(\.1) }
            var pending = Set(0 ..< 4)
            let result = graph.topologicalSort(using: .kahn().prioritizing(by: <))
            for vertex in result.sortedVertices {
                let blocked = Set(selected.filter { pending.contains($0.0) }.map(\.1))
                #expect(vertex == pending.subtracting(blocked).min())
                pending.remove(vertex)
            }
            #expect(pending.isEmpty)

            // Release a whole generation at once, preserving the graph's vertex order.
            var remaining = vertices
            var generations: [[Int]] = []
            while !remaining.isEmpty {
                let blocked = Set(selected.filter { remaining.contains($0.0) }.map(\.1))
                generations.append(remaining.filter { !blocked.contains($0) })
                remaining.removeAll { !blocked.contains($0) }
            }
            #expect(result.generations(in: graph) == generations, "mask \(mask)")
            #expect(graph.topologicalGenerations() == generations, "mask \(mask)")
        }
    }
#endif
