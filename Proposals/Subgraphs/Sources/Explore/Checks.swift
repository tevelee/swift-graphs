import Graphs

func checkSelections() {
    // The oracle uses the input pairs, independently of the library's incidence iterators.
    let vertices = Array(0 ..< 5)
    let pairs = vertices.flatMap { u in vertices.filter { $0 > u }.map { v in (u, v) } }
    for mask in 0 ..< 1024 {
        var base = WeightedGraph<Int, Int>(vertices: vertices) {}
        for (i, pair) in pairs.enumerated() where mask & (1 << i) != 0 {
            base.addEdge(from: pair.0, to: pair.1, value: i)
        }
        let graph = base.undirected()
        for subset in 0 ..< 32 {
            let selected = vertices.filter { subset & (1 << $0) != 0 }
            let sub = graph.induced(by: selected)
            let expected = pairs.indices.filter { i in
                mask & (1 << i) != 0 && selected.contains(pairs[i].0) && selected.contains(pairs[i].1)
            }
            precondition(sub.vertices() == selected)
            precondition(sub.edges().map { sub[$0] }.sorted() == expected, "mask \(mask) subset \(subset)")
            let crossing = pairs.indices.filter { i in
                mask & (1 << i) != 0 && selected.contains(pairs[i].0) != selected.contains(pairs[i].1)
            }
            precondition(sub.edgesLeaving().map { graph[$0] }.sorted() == crossing)
            let reversed = sub.reversed()
            for u in selected {
                let targets = expected.compactMap { i -> Int? in
                    let (a, b) = pairs[i]
                    if u == a { return b }
                    if u == b { return a }
                    return nil
                }
                precondition(sub.successors(of: u).sorted() == targets.sorted())
                precondition(reversed.successors(of: u).sorted() == targets.sorted())
            }
        }
        let selected = graph.edges().filter { graph[$0].isMultiple(of: 2) }
        let spanning = graph.retainingEdges(selected)
        let incident = graph.induced(byEdges: selected)
        let ids = pairs.indices.filter { mask & (1 << $0) != 0 && $0.isMultiple(of: 2) }
        precondition(Set(spanning.vertices()) == Set(vertices))
        precondition(Set(incident.vertices()) == Set(ids.flatMap { [pairs[$0].0, pairs[$0].1] }))
        precondition(spanning.edges().map { spanning[$0] }.sorted() == ids)
        precondition(incident.edges().map { incident[$0] }.sorted() == ids)
    }
    print("Verified 32,768 vertex selections and both edge operations on 1,024 graphs")
}

func checkIncidences() {
    let source = WeightedGraph<Int, Int>(vertices: [2]) {
        (0, 1, 7)
        (0, 1, 8)
        (1, 1, 9)
    }
    let g = source.undirected()
    let backwards = g.outgoingEdges(of: 1).first { g[$0] == 8 }!
    let loop = g.outgoingEdges(of: 1).first { g[$0] == 9 }!
    let selected = g.induced(byEdges: [backwards, backwards, loop])
    precondition(selected.vertices() == [1, 0] && selected.edgeCount == 2)
    precondition(selected.degree(of: 1) == 3 && selected.degree(of: 0) == 1)
    precondition(selected.outgoingEdges(of: 0).map { selected[$0] } == [8])
    precondition(g.induced(byEdges: []).vertexCount == 0)
    precondition(g.retainingEdges([]).vertexCount == 3)
    let directed = source.induced(by: [1, 2, 1])
    precondition(directed.vertices() == [1, 2] && directed.edgeCount == 1)
    precondition(directed.inDegree(of: 1) == 1 && directed.outDegree(of: 2) == 0)
    let repeated = InlineGraph(edges: [(0, 1), (0, 1), (1, 2)]).induced(by: [0, 1])
    precondition(repeated.outDegree(of: 0) == 2)
    print("Verified loops, reverse incidences, isolates, duplicates and parallel edges")
}
