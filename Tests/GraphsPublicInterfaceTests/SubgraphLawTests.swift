import Graphs
import Testing

struct SubgraphLawTests {
    // Derive expectations directly from input endpoint pairs. A failure's
    // graph mask and vertex subset are enough to replay it deterministically.
    @Test func allFiveVertexUndirectedSelections() {
        let vertices = Array(0 ..< 5)
        let pairs = vertices.flatMap { u in vertices.filter { $0 > u }.map { v in (u, v) } }
        for mask in 0 ..< 1024 {
            var base = WeightedGraph<Int, Int>(vertices: vertices) {}
            let ids = pairs.indices.filter { mask & (1 << $0) != 0 }
            for i in ids { base.addEdge(from: pairs[i].0, to: pairs[i].1, value: i) }
            let graph = base.undirected()
            for subset in 0 ..< 32 {
                let selected = vertices.filter { subset & (1 << $0) != 0 }
                let sub = graph.induced(by: selected)
                let expected = ids.filter { selected.contains(pairs[$0].0) && selected.contains(pairs[$0].1) }
                let crossing = ids.filter { selected.contains(pairs[$0].0) != selected.contains(pairs[$0].1) }
                guard sub.vertices() == selected, sub.edges().map({ sub[$0] }).sorted() == expected,
                    sub.edgesLeaving().map({ graph[$0] }).sorted() == crossing
                else {
                    Issue.record("Wrong selection for graph \(mask), subset \(subset)")
                    return
                }
                let reversed = sub.reversed()
                for u in selected {
                    let targets = expected.compactMap { i -> Int? in
                        let (a, b) = pairs[i]
                        if u == a { return b }
                        if u == b { return a }
                        return nil
                    }
                    guard sub.successors(of: u).sorted() == targets.sorted(),
                        reversed.successors(of: u).sorted() == targets.sorted()
                    else {
                        Issue.record("Wrong row at \(u) for graph \(mask), subset \(subset)")
                        return
                    }
                }
            }
            let selected = graph.edges().filter { graph[$0].isMultiple(of: 2) }
            let spanning = graph.retainingEdges(selected)
            let incident = graph.induced(byEdges: selected)
            let retained = ids.filter { $0.isMultiple(of: 2) }
            guard Set(spanning.vertices()) == Set(vertices),
                Set(incident.vertices()) == Set(retained.flatMap { [pairs[$0].0, pairs[$0].1] }),
                spanning.edges().map({ spanning[$0] }).sorted() == retained,
                incident.edges().map({ incident[$0] }).sorted() == retained
            else {
                Issue.record("Wrong edge selection for graph \(mask)")
                return
            }
        }
    }

    @Test func directedCutsFollowSelectionOrderAndTheImmediateBaseRows() {
        let vertices = [2, 0, 1]
        let pairs = [(1, 0), (0, 2), (2, 0), (0, 1), (1, 0), (2, 2), (1, 2), (2, 1)]
        var graph = WeightedGraph<Int, Int>(vertices: vertices) {}
        for (id, pair) in pairs.enumerated() {
            graph.addEdge(from: pair.0, to: pair.1, value: id)
        }
        for mask in 0 ..< 256 {
            let ids = pairs.indices.filter { mask & (1 << $0) != 0 }
            let indexed = graph.filterEdges { ids.contains(graph[$0]) }.indexingIncomingEdges()
            let reverse = indexed.reversed().memoized()
            // The index scans sources in vertex order, which differs from insertion order.
            let scanned = vertices.flatMap { u in ids.filter { pairs[$0].0 == u } }
            for subset in 0 ..< 8 {
                let selected = [1, 2, 0].filter { subset & (1 << $0) != 0 }
                let leaving = selected.flatMap { u in
                    ids.filter { pairs[$0].0 == u && !selected.contains(pairs[$0].1) }
                }
                let entering = selected.flatMap { v in
                    scanned.filter { pairs[$0].1 == v && !selected.contains(pairs[$0].0) }
                }
                let forward = indexed.induced(by: selected)
                let backward = reverse.induced(by: selected)
                guard forward.edgesLeaving().map({ graph[$0] }) == leaving,
                    forward.edgesEntering().map({ graph[$0] }) == entering,
                    backward.edgesLeaving().map({ graph[$0] }) == entering,
                    backward.edgesEntering().map({ graph[$0] }) == leaving
                else {
                    Issue.record("Wrong cut for edge mask \(mask), subset \(subset)")
                    return
                }
            }
        }
    }
}
