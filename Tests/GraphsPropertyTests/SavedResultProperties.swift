import Graphs
import Testing

/// Construct the answers without a solver so these checks run with every optional trait disabled.
@Suite(.replaySeed)
struct SavedResultProperties {
    @Test func savedMatchingsAgreeWithAllDisjointSelections() throws {
        // Each pair may have neither direction, either one, or both. Keep isolated vertices after edits.
        let pairs = [(0, 2), (0, 3), (1, 2), (1, 3)]
        let offers = (pairs + pairs.map { ($0.1, $0.0) }).map(SimpleEdge.init)
        let original = InlineGraph(vertices: 0 ..< 4, edges: offers)
        let jobs = try #require(original.bipartiteView { $0 < 2 ? .left : .right })
        var listings: [[SimpleEdge<Int>]] = [[]]
        for offer in offers {
            listings += listings.map { $0 + [offer] }
        }
        let selections = listings.filter { edges in
            Set(edges.flatMap { [$0.source, $0.destination] }).count == 2 * edges.count
        }
        let saved = try selections.map { edges in
            try #require(MatchingResult(matchingEdges: edges, in: jobs))
        }

        for edges in listings {
            let graph = InlineGraph(vertices: 0 ..< 4, edges: edges)
            let current = try #require(graph.bipartiteView { $0 < 2 ? .left : .right })
            let present = Set(edges)
            let maximum = selections.filter { present.isSuperset(of: $0) }.map(\.count).max() ?? 0

            for (selection, result) in zip(selections, saved) {
                var context: String { "saved \(selection), current \(edges), maximum \(maximum)" }
                let intact = present.isSuperset(of: selection)
                let optimal = selection.count == maximum
                do {
                    let cover = try result.verify(in: current)
                    guard intact, optimal, cover.count == maximum,
                        edges.allSatisfy({ cover.contains($0.source) || cover.contains($0.destination) })
                    else {
                        Issue.record("Accepted \(context) with cover \(cover)")
                        return
                    }
                } catch let error as VerificationError {
                    let expected: VerificationError = intact ? .augmentingPath : .invalidMatching
                    guard !intact || !optimal, error == expected else {
                        Issue.record("Unexpected \(error) for \(context)")
                        return
                    }
                }
            }
        }
    }

    @Test func savedFlowsAgreeWithTwoIndependentRoutes() throws {
        // The direct route and the route through 1 can be filled independently.
        let edges = [(0, 1), (1, 2), (0, 2)].map(SimpleEdge.init)
        let graph = InlineGraph(vertices: 0 ... 2, edges: edges)
        let amounts = 0 ... 2
        let triples = amounts.flatMap { a in
            amounts.flatMap { b in amounts.map { c in [a, b, c] } }
        }

        for limits in triples {
            let capacity = Dictionary(uniqueKeysWithValues: zip(edges, limits))
            let via = min(limits[0], limits[1])
            let maximum = via + limits[2]
            for sent in triples {
                let flows = Dictionary(uniqueKeysWithValues: zip(edges, sent))
                let residuals = Dictionary(uniqueKeysWithValues: zip(edges, zip(limits, sent).map(-)))
                for value in 0 ... 4 {
                    // Both cuts certify the optimum when the two legs tie, even at zero capacity.
                    for leg in 0 ... 1 {
                        let result = MaximumFlowResult(
                            flowValue: value,
                            edgeFlows: flows,
                            residualCapacities: residuals,
                            cutEdges: [edges[leg], edges[2]],
                            sourceSideVertices: leg == 0 ? [0] : [0, 1],
                            sinkSideVertices: leg == 0 ? [1, 2] : [2]
                        )
                        let valid = sent == [via, via, limits[2]] && value == maximum && limits[leg] == via
                        var context: String { "limits \(limits), sent \(sent), value \(value), cut leg \(leg)" }
                        do {
                            try result.verify(in: graph, from: 0, to: 2, capacity: .edge { capacity[$0] ?? -1 })
                        } catch let error as VerificationError {
                            if !valid && [.invalidCapacity, .invalidFlow, .invalidCut].contains(error) { continue }
                            Issue.record("Unexpected \(error) for \(context)")
                            return
                        }
                        if !valid {
                            Issue.record("Accepted \(context)")
                            return
                        }
                    }
                }
            }
        }
    }
}
