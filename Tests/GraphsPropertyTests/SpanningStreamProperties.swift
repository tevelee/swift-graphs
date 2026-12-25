#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    @Suite(.replaySeed)
    struct SpanningStreamProperties {
        private typealias Input = SinglePassGraph
        private typealias View = UndirectedGraphView<Input>
        private typealias Edge = View.EdgeDescriptor

        private func checkStream<A: SpanningTreeEdgesAlgorithm<View, Int>>(
            _ strategy: A,
            _ spec: GraphSpec,
            expected: [Edge]
        ) -> String? where A.Event == MinimumSpanningTreeEvent<Int, Edge, Int> {
            let input = Input(spec)
            var added: [Edge] = []
            var weights: [Int] = []
            let stream = input.undirected().spanningTreeEdges(using: strategy).observing {
                if case .edgeAdded(let edge, let weight) = $0 {
                    added.append(edge)
                    weights.append(weight)
                }
            }
            let iterator = stream.makeIterator()
            guard added.isEmpty else { return "accepted an edge before the first request" }
            for (index, edge) in expected.enumerated() {
                guard iterator.next() == edge else { return "stream changed incidence at offset \(index)" }
                guard added.count == index + 1, added.last == edge else { return "edgeAdded out of step with selection" }
            }
            guard iterator.next() == nil, added == expected else { return "unexpected trailing selection" }
            guard weights == expected.map({ spec.arcs[$0.base].weight }) else { return "edgeAdded reported the wrong weights" }
            return input.reopened ? "stream reopened a listing or row" : nil
        }

        @Test func signedWeightsTakePrecedenceOverLinkOrder() {
            let inputs = SmallGraphs.upTo(3, loops: false, choices: [[], [-1], [0], [1]])
            everyGraph(inputs, "signed spanning forests") { spec in
                let cost = CostDefinition<View, Int>.edge { spec.arcs[$0.base].weight }
                func later(_ a: Edge, _ b: Edge) -> Bool { a.base > b.base }
                let forests = [
                    ("Prim", Input(spec).undirected().minimumSpanningForest(using: .prim(weight: cost).breakingTies(by: later))),
                    ("Kruskal", Input(spec).undirected().minimumSpanningForest(using: .kruskal(weight: cost).breakingTies(by: later))),
                    ("Borůvka", Input(spec).undirected().minimumSpanningForest(using: .boruvka(weight: cost).breakingTies(by: later))),
                ]

                // The cycle certificate sees a single strict order. A unit of weight
                // outweighs the entire range of edge IDs, so later links win only ties.
                var ranked = spec
                for index in spec.arcs.indices {
                    ranked.arcs[index].weight = spec.arcs[index].weight * spec.arcs.count - index
                }
                for (name, forest) in forests {
                    let chosen = forest.edges().map(\.base)
                    if let problem = Certificates.minimumForest(ranked, chosen: chosen) { return "\(name): \(problem)" }
                    let total = chosen.reduce(0) { $0 + spec.arcs[$1].weight }
                    if forest.totalWeight != total { return "\(name) reported the wrong signed total" }
                }
                return nil
            }
        }

        /// Observers hear that each edge was either added or skipped. Prim leaves out edges between vertices that it already has.
        @Test func observersHearWhatHappensToEveryEdge() {
            everyGraph(SmallGraphs.simple + SmallGraphs.weighted + SmallGraphs.multi, "added and skipped edges") { spec in
                let cost = CostDefinition<View, Int>.edge { spec.arcs[$0.base].weight }
                func check<A: MinimumSpanningForestAlgorithm<View, Int>>(_ strategy: A, reportsAll: Bool = true) -> String?
                where A.Event == MinimumSpanningTreeEvent<Int, Edge, Int> {
                    var added: [Int] = []
                    var skipped: [Int] = []
                    let forest = Input(spec).undirected().minimumSpanningForest(
                        using: strategy.observing { event in
                            switch event {
                                case .edgeAdded(let edge, _): added.append(edge.base)
                                case .edgeSkipped(let edge, _): skipped.append(edge.base)
                                default: break
                            }
                        }
                    )
                    if forest.edges().map(\.base) != added { return "added \(added)" }
                    if !Set(added).isDisjoint(with: skipped) { return "skipped edges of the forest: \(skipped)" }
                    if reportsAll && (added + skipped).sorted() != Array(spec.arcs.indices) { return "skipped \(skipped) next to \(added)" }
                    return nil
                }
                if let problem = check(Kruskal(edgeWeight: cost)) { return "Kruskal \(problem)" }
                if let problem = check(Boruvka(edgeWeight: cost)) { return "Borůvka \(problem)" }
                if let problem = check(Prim(edgeWeight: cost), reportsAll: false) { return "Prim \(problem)" }
                return nil
            }
        }

        @Test func forestsAndStreamsAgreeOnSinglePassInputs() {
            everyGraph(SmallGraphs.weighted + SmallGraphs.multi, "single-pass spanning forests") { spec in
                let cost = CostDefinition<View, Int>.edge { spec.arcs[$0.base].weight }
                // Ordering equal weights by original ID makes the selected link set unique.
                let prim = Prim(edgeWeight: cost).breakingTies { $0.base < $1.base }
                let kruskal = Kruskal(edgeWeight: cost).breakingTies { $0.base < $1.base }
                let boruvka = Boruvka(edgeWeight: cost).breakingTies { $0.base < $1.base }
                let first = Input(spec)
                let second = Input(spec)
                let third = Input(spec)
                let grown = first.undirected().minimumSpanningForest(using: prim)
                let sorted = second.undirected().minimumSpanningForest(using: kruskal)
                let merged = third.undirected().minimumSpanningForest(using: boruvka)
                let ids = grown.edges().map(\.base).sorted()
                let selected = GraphSpec(vertexCount: spec.vertexCount, arcs: ids.map { spec.arcs[$0] })
                let weight = selected.arcs.reduce(0) { $0 + $1.weight }
                let components = spec.weakComponents
                if let failure = violated([
                    "reopened a listing or row": !first.reopened && !second.reopened && !third.reopened,
                    "lost isolates": [grown, sorted, merged].allSatisfy { $0.vertices().sorted() == Array(spec.vertices) },
                    "different link sets": [sorted, merged].allSatisfy { $0.edges().map(\.base).sorted() == ids },
                    "wrong component coverage": selected.weakComponents == components,
                    "cycle in selection": ids.count == spec.vertexCount - components.count,
                    "wrong weight": weight == spec.minimumForestWeight,
                    "incorrect reported weight": [grown, sorted, merged].allSatisfy { $0.totalWeight == weight },
                ]) {
                    return failure
                }
                if let error = checkStream(prim, spec, expected: grown.edges()) { return "Prim: \(error)" }
                if let error = checkStream(kruskal, spec, expected: sorted.edges()) { return "Kruskal: \(error)" }

                for root in spec.vertices {
                    let input = Input(spec)
                    let strategy = prim.startingAt(root)
                    guard let tree = input.undirected().minimumSpanningTree(using: strategy),
                        let component = components.first(where: { $0.contains(root) }),
                        !input.reopened, Set(tree.vertices()) == component,
                        tree.totalWeight == tree.edges().reduce(0, { $0 + spec.arcs[$1.base].weight }),
                        tree.edges().map(\.base).sorted() == ids.filter({ component.contains(spec.arcs[$0].source) })
                    else { return "incorrect component rooted at \(root)" }
                    if let error = checkStream(strategy, spec, expected: tree.edges()) { return "Prim from \(root): \(error)" }
                }
                return nil
            }
        }
    }
#endif
