#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @testable import Graphs
    import Testing

    struct SPFATests {

        typealias Arc = (from: Int, to: Int, weight: Double)

        struct Network {
            let count: Int
            let arcs: [Arc]

            // Enumerate simple paths. Closing a path back to an ancestor exposes
            // the cost of the cycle independently of the cost to reach it.
            func reference(from source: Int) -> (distances: [Double?], negativeCycle: Bool) {
                var best = [Double?](repeating: nil, count: count)
                var prefix = best
                var negativeCycle = false
                func visit(_ vertex: Int, cost: Double) {
                    prefix[vertex] = cost
                    best[vertex] = min(best[vertex] ?? cost, cost)
                    for arc in arcs where arc.from == vertex {
                        let next = cost + arc.weight
                        if let earlier = prefix[arc.to] {
                            if next < earlier { negativeCycle = true }
                        } else {
                            visit(arc.to, cost: next)
                        }
                    }
                    prefix[vertex] = nil
                }
                visit(source, cost: 0)
                return (best, negativeCycle)
            }

            // Each of the six directed edges is absent, negative or positive.
            static func signedTriangle(_ code: Int) -> Self {
                var digits = code
                var arcs: [Arc] = []
                for from in 0 ..< 3 {
                    for to in 0 ..< 3 where from != to {
                        let digit = digits % 3
                        digits /= 3
                        if digit != 0 { arcs.append((from, to, digit == 1 ? -1 : 1)) }
                    }
                }
                return Self(count: 3, arcs: arcs)
            }
        }

        @Test func exactCheckPropagatesDownTheChainInOneSweep() {
            final class Counter { var additions = 0 }
            struct Amount: AdditiveArithmetic, Comparable {
                var value: Int
                var counter: Counter?
                static var zero: Self { Self(value: 0) }
                static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
                static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
                static func + (lhs: Self, rhs: Self) -> Self {
                    let counter = lhs.counter ?? rhs.counter
                    counter?.additions += 1
                    return Self(value: lhs.value + rhs.value, counter: counter)
                }
                static func - (lhs: Self, rhs: Self) -> Self {
                    Self(value: lhs.value - rhs.value, counter: lhs.counter ?? rhs.counter)
                }
            }

            // Follow n-1 descending edges of cost -1. The return edge costs n,
            // so the cycle is positive. Sweeping in vertex order takes n passes.
            let n = 256
            let counter = Counter()
            var labels = RelaxationLabels<Amount>(vertexCount: n, sources: 0 ..< n)
            let cycle = labels.hiddenCycle(
                cancellation: GraphCancellation(enabled: false),
                outgoing: { CollectionOfOne($0) },
                destination: { $0 == 0 ? n - 1 : $0 - 1 },
                weight: { Amount(value: $0 == 0 ? n : -1, counter: counter) }
            )
            #expect(cycle == nil)
            // One sweep improves the labels and one confirms them. Each offer
            // and comparison combines at most one part, with two additions each.
            #expect(counter.additions <= 2 * n * 4)
        }

        static var examples: [Network] {
            [
                Network(count: 1, arcs: []),
                Network(count: 2, arcs: []),
                Network(count: 3, arcs: [(0, 1, 2), (1, 2, 3)]),
                Network(count: 3, arcs: [(0, 1, 2), (1, 2, -1)]),
                Network(count: 3, arcs: [(0, 1, 1), (1, 2, 1), (2, 0, -3)]),
                Network(count: 3, arcs: [(0, 1, 1), (1, 2, -2), (0, 2, 3)]),
                Network(count: 3, arcs: [(0, 1, 2), (1, 2, 3), (0, 2, 10)]),
                Network(count: 4, arcs: [(0, 1, 3), (1, 3, 7), (0, 2, 1), (2, 3, 4)]),
                Network(count: 4, arcs: [(0, 1, 2), (1, 1, -1), (2, 3, 0)]),
                Network(count: 4, arcs: [(0, 1, 3), (0, 2, 5), (1, 3, 0), (2, 1, -4)]),
            ]
        }

        @Test(arguments: examples + (0 ..< 729).map(Network.signedTriangle))
        func signedPaths(_ network: Network) {
            let expected = (0 ..< network.count).map(network.reference)
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                let vertices = (0 ..< network.count).map { _ in graph.addVertex() }
                for arc in network.arcs {
                    graph.addEdge(from: vertices[arc.from], to: vertices[arc.to]) { $0.weight = arc.weight }
                }
                for (i, source) in vertices.enumerated() {
                    let result = graph.shortestPaths(from: source, using: .spfa(weight: .property(\.weight)))
                    let row = expected[i]
                    #expect(result.isComplete, "\(backend) source \(i)")
                    #expect(result.hasNegativeCycle == row.negativeCycle, "\(backend) source \(i)")
                    for (j, target) in vertices.enumerated() {
                        let context = "\(backend) \(i)→\(j)"
                        let path = result.path(from: source, to: target, in: graph)
                        if row.negativeCycle {
                            #expect(path == nil, "\(context)")
                            continue
                        }
                        let cost = row.distances[j]
                        let distance = cost.map(Cost.finite) ?? .infinite
                        #expect(result.distances[target] == distance, "\(context)")
                        let actual = path?.edges.reduce(0.0) { $0 + graph[$1].weight }
                        #expect(actual == cost, "\(context)")
                        if let path {
                            #expect(path.source == source && path.destination == target, "\(context)")
                            #expect(path.vertices.first == source && path.vertices.last == target, "\(context)")
                            #expect(Set(path.vertices).count == path.vertices.count, "\(context)")
                            let steps = zip(path.vertices, path.vertices.dropFirst())
                            let connected = zip(path.edges, steps).allSatisfy { edge, step in
                                graph.source(of: edge) == step.0 && graph.destination(of: edge) == step.1
                            }
                            #expect(connected && path.vertices.count == path.edges.count + 1, "\(context)")
                        }
                    }
                }
            }
            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = AdjacencyList.CSR.Indexed()
                check(&g2, "CSR")
                var g3 = AdjacencyList.COO.Indexed()
                check(&g3, "COO")
            #endif
        }

        // MARK: - Observation Support

        @Test func observationReceivesProgressEvents() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }

            graph.addEdge(from: a, to: b) { $0.weight = 2 }

            var examinedVertices: [String] = []
            var relaxedEdges: [AdjacencyList.EdgeDescriptor] = []
            var relaxedCosts: [Double] = []

            let spfa = SPFARun(on: graph, edgeWeight: .property(\.weight))
            let observation = AlgorithmObservation<SPFA<AdjacencyList, Double>.Event> { event in
                switch event {
                    case .vertexExamined(let vertex):
                        examinedVertices.append(graph[vertex].label)
                    case .edgeRelaxed(let relaxation):
                        relaxedEdges.append(relaxation.edge)
                        relaxedCosts.append(relaxation.newCost)
                    default:
                        break
                }
            }
            _ = spfa.shortestPathsFromSource(a, observation: observation)

            #expect(examinedVertices.contains("A"))
            #expect(examinedVertices.contains("B"))
            #expect(relaxedEdges.count == 1)
            #expect(relaxedCosts == [2])
        }

        @Test func negativeCycleObservation() {
            var graph = AdjacencyList()

            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }

            graph.addEdge(from: a, to: b) { $0.weight = 1 }
            graph.addEdge(from: b, to: c) { $0.weight = 1 }
            graph.addEdge(from: c, to: a) { $0.weight = -3 }

            var negativeCycleDetected = false

            let spfa = SPFARun(on: graph, edgeWeight: .property(\.weight))
            let observation = AlgorithmObservation<SPFA<AdjacencyList, Double>.Event> { event in
                guard case .negativeCycleDetected = event else { return }
                negativeCycleDetected = true
            }
            let result = spfa.shortestPathsFromSource(a, observation: observation)

            #expect(result.hasNegativeCycle == true)
            #expect(negativeCycleDetected == true)
        }

        /// Exercises all five SPFA events through a composed observation pair.
        ///
        /// Graph: a→b(1), a→c(1), b→c(5) — c settles via a→c (cost 1), not b→c (cost 6).
        /// - `examineVertex` fires for a, b, c as they are dequeued.
        /// - `examineEdge` fires for each of the 3 edges.
        /// - `edgeRelaxed` fires for a→b and a→c.
        /// - `edgeNotRelaxed` fires for b→c (c already at cost 1; b→c would be 6).
        @Test func composedObservationsReceiveAllEventsInOrder() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            // a→b and a→c cost 1; b→c costs 5 so c settles via a→c (dist=1), not b→c (dist=6)
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: a, to: c) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = 5.0 }

            var examined1 = 0
            var examined2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var relaxed1 = 0
            var relaxed2 = 0
            var notRelaxed1 = 0
            var notRelaxed2 = 0
            var observationOrder: [Int] = []

            let algorithm = SPFA<AdjacencyList, Double>(weight: .property(\.weight))
                .observing { event in
                    observationOrder.append(1)
                    switch event {
                        case .vertexExamined: examined1 += 1
                        case .edgeExamined: examEdge1 += 1
                        case .edgeRelaxed: relaxed1 += 1
                        case .edgeNotRelaxed: notRelaxed1 += 1
                        case .negativeCycleDetected: break
                    }
                }
                .observing { event in
                    observationOrder.append(2)
                    switch event {
                        case .vertexExamined: examined2 += 1
                        case .edgeExamined: examEdge2 += 1
                        case .edgeRelaxed: relaxed2 += 1
                        case .edgeNotRelaxed: notRelaxed2 += 1
                        case .negativeCycleDetected: break
                    }
                }
            _ = graph.shortestPaths(from: a, using: algorithm)

            #expect(examined1 >= 1, "examineVertex fires as vertices are dequeued")
            #expect(examined2 >= 1)
            #expect(examEdge1 == 3, "examineEdge fires for all 3 edges")
            #expect(examEdge2 == 3)
            #expect(relaxed1 == 2, "a→b and a→c both improve their targets")
            #expect(relaxed2 == 2)
            #expect(notRelaxed1 >= 1, "b→c does not improve c (already at cost 1)")
            #expect(notRelaxed2 >= 1)
            // Both composed observations must see identical event counts and attachment order.
            #expect(examined1 == examined2)
            #expect(examEdge1 == examEdge2)
            #expect(relaxed1 == relaxed2)
            #expect(notRelaxed1 == notRelaxed2)
            #expect(observationOrder.enumerated().allSatisfy { index, value in value == (index % 2) + 1 })
        }

        /// Ensures `negativeCycleDetected` propagates through composed observations.
        ///
        /// Graph: a→b(1), b→c(-3), c→a(1) forms a negative cycle (total weight: -1).
        /// Both composed observations must receive the detection event.
        @Test func composedObservationsReceiveNegativeCycleEvent() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b) { $0.weight = 1.0 }
            graph.addEdge(from: b, to: c) { $0.weight = -3.0 }
            graph.addEdge(from: c, to: a) { $0.weight = 1.0 }

            var detected1 = 0
            var detected2 = 0

            let algorithm = SPFA<AdjacencyList, Double>(weight: .property(\.weight))
                .observing(SPFA<AdjacencyList, Double>.EventCases.negativeCycleDetected) { _ in
                    detected1 += 1
                }
                .observing(SPFA<AdjacencyList, Double>.EventCases.negativeCycleDetected) { _ in
                    detected2 += 1
                }
            _ = graph.shortestPaths(from: a, using: algorithm)

            #expect(detected1 >= 1, "negativeCycleDetected must reach the first observation")
            #expect(detected2 >= 1, "negativeCycleDetected must reach the second observation")
            #expect(detected1 == detected2, "both composed observers see the same detection events")
        }
    }

#endif
