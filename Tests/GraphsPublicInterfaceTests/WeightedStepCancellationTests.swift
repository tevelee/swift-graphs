#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct WeightedStepCancellationTests {
        enum Strategy: CaseIterable { case dijkstra, uniform, star }
        enum Stop: CaseIterable { case weight, projection, addition, limit, lookup, comparison, update }

        private final class Probe {
            let stop: Stop
            var interrupted = false
            var extra: [Stop] = []
            var nextLabelOperation: Stop?
            var offers = 0

            init(_ stop: Stop) { self.stop = stop }

            func visit(_ step: Stop) {
                if interrupted {
                    extra.append(step)
                } else if step == stop {
                    interrupted = true
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            }
        }

        private struct Vertex: Hashable {
            let id: Int
            let probe: Probe
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                if let step = probe.nextLabelOperation {
                    probe.nextLabelOperation = nil
                    probe.visit(step)
                }
                hasher.combine(id)
            }
        }

        private struct Toll: NonnegativeWeight {
            let probe: Probe
            var distance: Distance {
                probe.visit(.projection)
                return Distance(value: probe.offers == 1 ? 3 : 1, probe: probe)
            }
        }

        private struct Distance: Comparable, AdditiveArithmetic {
            let value: Int
            let probe: Probe?
            static var zero: Self { Self(value: 0, probe: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
            static func < (lhs: Self, rhs: Self) -> Bool {
                if lhs.value == 10 && rhs.value == 1 {
                    rhs.probe?.visit(.limit)
                    rhs.probe?.nextLabelOperation = .lookup
                } else if lhs.value == 1 && rhs.value == 3 {
                    lhs.probe?.visit(.comparison)
                    lhs.probe?.nextLabelOperation = .update
                }
                return lhs.value < rhs.value
            }
            static func + (lhs: Self, rhs: Self) -> Self {
                rhs.probe?.visit(.addition)
                return Self(value: lhs.value + rhs.value, probe: lhs.probe ?? rhs.probe)
            }
            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, probe: lhs.probe ?? rhs.probe)
            }
        }

        @Test(arguments: Strategy.allCases, Stop.allCases)
        func cancellationStopsRelaxation(strategy: Strategy, stop: Stop) async {
            await Task {
                typealias Input = InlineGraph<Vertex, SimpleEdge<Vertex>>
                let probe = Probe(stop)
                let source = Vertex(id: 0, probe: probe)
                let target = Vertex(id: 1, probe: probe)
                var input = Input()
                _ = input.addVertex(source)
                _ = input.addVertex(target)
                // A cheaper second offer exercises comparison with an existing label.
                _ = input.addEdge(from: source, to: target)
                _ = input.addEdge(from: source, to: target)
                let completed = try? input.withTaskCancellation { graph in
                    let weight = CostDefinition<CancellableGraphView<Input>, Toll>.edge { _ in
                        probe.offers += 1
                        probe.visit(.weight)
                        return Toll(probe: probe)
                    }
                    let limit = Distance(value: 10, probe: nil)
                    let vertices: [Vertex]
                    switch strategy {
                        case .dijkstra: vertices = graph.search(from: source, using: .dijkstra(weight: weight).withinCost(limit)).map(\.currentVertex)
                        case .uniform: vertices = graph.search(from: source, using: .uniformCostSearch(weight: weight).withinCost(limit)).map(\.currentVertex)
                        case .star:
                            vertices = graph.search(from: source, using: .aStar(weight: weight, heuristic: .uniform(Distance.zero)).withinCost(limit)).map(
                                \.currentVertex
                            )
                    }
                    #expect(vertices.isEmpty)
                    return true
                }
                #expect(completed == nil)
                #expect(probe.interrupted)
                #expect(probe.extra.isEmpty)
            }.value
        }
    }
#endif
