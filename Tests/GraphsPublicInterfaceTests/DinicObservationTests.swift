#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct DinicObservationTests {
        private typealias Edge = SimpleEdge<Int>

        private enum Step: Equatable {
            case examine(Edge, Int)
            case augment([Edge], Int)
            case update(Edge, Int)
            case block(Edge)
        }

        @Test(arguments: [false, true])
        func residualChecksAndSaturationBracketEachPush(writeMap: Bool) {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            let inlet = Edge(source: 0, destination: 1)
            let outlet = Edge(source: 1, destination: 2)
            var steps: [Step] = []
            let algorithm = Dinic<InlineGraph<Int, Edge>, Int>(capacity: .edge { $0 == inlet ? 3 : 2 }).observing { event in
                switch event {
                    case .edgeExamined(let check): steps.append(.examine(check.edge, check.residualCapacity))
                    case .pathAugmentationStarted(let path): steps.append(.augment(path.edges, path.flow))
                    case .flowUpdated(let update): steps.append(.update(update.edge, update.flow))
                    case .edgeBlocked(let edge): steps.append(.block(edge))
                    default: break
                }
            }
            if writeMap {
                var flows = DictionaryPropertyMap<Edge, Int>(defaultValue: -1)
                let value = graph.maximumFlow(from: 0, to: 2, storingEdgeFlowsIn: &flows, using: algorithm)
                #expect(value == 2 && flows[inlet] == 2 && flows[outlet] == 2)
            } else {
                let result = graph.maximumFlow(from: 0, to: 2, using: algorithm)
                #expect(result.flowValue == 2)
                #expect(result.minCutEdges == [outlet])
            }
            #expect(
                steps == [
                    .examine(inlet, 3), .examine(inlet, 0), .examine(outlet, 2),
                    .augment([inlet, outlet], 2), .update(outlet, 2), .block(outlet), .update(inlet, 2),
                    .examine(inlet, 1), .examine(inlet, 2), .examine(outlet, 0),
                ]
            )
        }

        @Test func blockingFlowReportsIndependentPathsAfterBacktracking() {
            // Both paths share the inlet. Vertex 3 is a dead end between the two branches.
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (1, 3), (1, 4), (2, 5), (4, 5)])
            let inlet = Edge(source: 0, destination: 1)
            var searches = 0
            var paths: [[Edge]] = []
            let algorithm = Dinic<InlineGraph<Int, Edge>, Int>(capacity: .edge { $0 == inlet ? 2 : 1 }).observing { event in
                switch event {
                    case .blockingFlowSearchStarted: searches += 1
                    case .pathAugmentationStarted(let path): paths.append(path.edges)
                    default: break
                }
            }
            let result = graph.maximumFlow(from: 0, to: 5, using: algorithm)
            #expect(result.flowValue == 2)
            #expect(searches == 1)
            #expect(
                paths == [
                    [inlet, Edge(source: 1, destination: 2), Edge(source: 2, destination: 5)],
                    [inlet, Edge(source: 1, destination: 4), Edge(source: 4, destination: 5)],
                ]
            )
        }

        @Test func reroutingKeepsTheOriginalDescriptorForBackwardArcs() {
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (1, 4), (2, 3), (3, 5), (4, 5)])
            var paths: [[Edge]] = []
            let result = graph.maximumFlow(
                from: 0,
                to: 5,
                using: .dinic(capacity: .uniform(1)).observing { event in
                    if case .pathAugmentationStarted(let path) = event { paths.append(path.edges) }
                }
            )
            let undone = Edge(source: 1, destination: 3)
            #expect(result.flowValue == 2)
            #expect(result.flow(through: undone) == 0)
            #expect(paths.count == 2)
            #expect(
                paths.last == [
                    Edge(source: 0, destination: 2), Edge(source: 2, destination: 3), undone,
                    Edge(source: 1, destination: 4), Edge(source: 4, destination: 5),
                ]
            )
        }
    }
#endif
