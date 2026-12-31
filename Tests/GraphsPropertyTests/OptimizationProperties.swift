#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import PropertyBased
    import Testing

    /// Spanning forests, flows and cuts checked against exhaustive enumeration on graphs of at most seven vertices.
    @Suite(.replaySeed)
    struct OptimizationProperties {

        @Test func spanningForestsHaveMinimumWeight() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let costs = undirected.costFromBase(built.weight)
                let forests = [
                    ("Kruskal", undirected.minimumSpanningForest(using: .kruskal(weight: costs))),
                    ("Prim", undirected.minimumSpanningForest(using: .prim(weight: costs))),
                    ("Borůvka", undirected.minimumSpanningForest(using: .boruvka(weight: costs))),
                ]
                let components = spec.weakComponents.count
                for (name, forest) in forests {
                    let ids = forest.edges().map { built.id($0.base) }
                    let chosen = GraphSpec(vertexCount: spec.vertexCount, arcs: ids.map { spec.arcs[$0] })
                    let weight = ids.reduce(0) { $0 + spec.arcs[$1].weight }
                    #expect(Set(ids).count == ids.count, "\(name) repeats an edge")
                    #expect(ids.count == spec.vertexCount - components, "\(name) edge count")
                    #expect(chosen.weakComponents == spec.weakComponents, "\(name) spans every component")
                    #expect(weight == spec.minimumForestWeight, "\(name) weight is minimal")
                    #expect(forest.totalWeight == Double(weight), "\(name) reported weight")
                }
                for (name, forest) in [
                    ("Kruskal", built.graph.minimumSpanningForest(using: .kruskal(weight: built.weight))),
                    ("Prim", built.graph.minimumSpanningForest(using: .prim(weight: built.weight))),
                    ("Borůvka", built.graph.minimumSpanningForest(using: .boruvka(weight: built.weight))),
                ] {
                    #expect(forest.edgeCount == spec.vertexCount - components, "\(name) edge count without the undirected view")
                    #expect(forest.totalWeight == Double(spec.minimumForestWeight), "\(name) weight without the undirected view")
                }
            }
        }

        @Test func maximumFlowEqualsMinimumCut() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(weights: 0 ... 4), GraphGen.vertex, GraphGen.vertex) { spec, a, b in
                guard spec.vertexCount >= 2 else { return }
                let s = a % spec.vertexCount
                let t = (s + 1 + b % (spec.vertexCount - 1)) % spec.vertexCount
                let built = Built(spec)
                let source = built.vertices[s]
                let sink = built.vertices[t]
                let expected = spec.minimumCutCapacity(from: s, to: t)
                let results = [
                    ("Ford–Fulkerson", built.graph.flow(from: source, to: sink).maximum(using: .fordFulkerson(capacity: built.capacity))),
                    ("Edmonds–Karp", built.graph.flow(from: source, to: sink).maximum(using: .edmondsKarp(capacity: built.capacity))),
                    ("Dinic", built.graph.flow(from: source, to: sink).maximum(using: .dinic(capacity: built.capacity))),
                ]
                for (name, result) in results {
                    #expect(result.flowValue == expected, "\(name) value")
                    let flows = built.edges.map(result.flow(through:))
                    let withinCapacity = zip(flows, spec.arcs).allSatisfy { (0 ... $1.weight).contains($0) }
                    #expect(withinCapacity, "\(name) flows \(flows) exceed capacities")
                    var net = Array(repeating: 0, count: spec.vertexCount)
                    for (flow, arc) in zip(flows, spec.arcs) {
                        net[arc.source] += flow
                        net[arc.target] -= flow
                    }
                    let balance = spec.vertices.map { $0 == s ? expected : ($0 == t ? -expected : 0) }
                    #expect(net == balance, "\(name) conservation")
                }
            }
        }

        @Test func stoerWagnerFindsAGlobalMinimumCut() async {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let result = undirected.minimumCut(using: .stoerWagner(weight: undirected.costFromBase(built.weight)))
                #expect((result != nil) == (spec.vertexCount >= 2), "a cut exists exactly when there are two vertices")
                guard let result, spec.vertexCount >= 2 else { return }
                let side = Set(result.partitionA.map(built.id))
                let other = Set(result.partitionB.map(built.id))
                #expect(!side.isEmpty && !other.isEmpty && side.isDisjoint(with: other), "nontrivial bipartition")
                #expect(side.union(other) == Set(spec.vertices), "bipartition covers the graph")
                let crossing = spec.arcs.indices.filter { side.contains(spec.arcs[$0].source) != side.contains(spec.arcs[$0].target) }
                let crossingWeight = crossing.reduce(0) { $0 + spec.arcs[$1].weight }
                for vertex in built.vertices {
                    for edge in undirected.outgoingEdges(of: vertex) {
                        #expect(result.isCutEdge(edge) == crossing.contains(built.id(edge.base)))
                    }
                }
                #expect(result.cutWeight == Double(spec.globalMinimumCut), "minimum weight")
                #expect(result.cutWeight == Double(crossingWeight), "reported weight matches the reported sides")
                #expect(result.cutEdges.map { built.id($0.base) }.sorted() == crossing, "reported crossing edges")
                let oneWay = built.graph.minimumCut(using: .stoerWagner(weight: built.weight))
                #expect(oneWay?.cutWeight == result.cutWeight, "one-way edges join both endpoints")
                #expect(oneWay?.partitionA == result.partitionA && oneWay?.cutEdges == result.cutEdges.map(\.base), "the same cut without the view")
            }
        }
    }
#endif
