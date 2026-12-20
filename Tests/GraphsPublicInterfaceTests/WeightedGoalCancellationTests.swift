#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct WeightedGoalCancellationTests {
        final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }
        }

        enum Strategy: CaseIterable {
            case dijkstra, uniform, star, dial, zeroOne
        }

        @Test(arguments: Strategy.allCases, [false, true])
        func finalLookup(strategy: Strategy, interrupt: Bool) async throws {
            try await Task {
                let source = Vertex()
                let target = Vertex()
                let input = InlineGraph<Vertex, SimpleEdge<Vertex>>(edges: [(source, target)])
                let graph = try input.withTaskCancellation { $0 }
                func matches(_ vertex: Vertex) -> Bool {
                    guard vertex === target else { return false }
                    // Arm cancellation only after the search has found its goal.
                    if interrupt {
                        target.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    return true
                }
                let distance: Int?
                switch strategy {
                    case .dijkstra:
                        distance = graph.shortestDistance(from: source, until: matches, using: .dijkstra(weight: .unit))
                            .map { Int($0) }
                    case .uniform:
                        distance = graph.shortestDistance(from: source, until: matches, using: .uniformCostSearch(weight: .unit))
                            .map { Int($0) }
                    case .star:
                        distance = graph.shortestDistance(from: source, until: matches, using: .aStar(weight: .unit, heuristic: .uniform(0)))
                            .map { Int($0) }
                    case .dial:
                        distance = graph.shortestDistance(from: source, until: matches, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
                    case .zeroOne:
                        distance = graph.shortestDistance(from: source, until: matches, using: .zeroOneBFS(weight: .uniform(1)))
                }
                #expect(Task.isCancelled == interrupt)
                #expect(distance == (interrupt ? nil : 1))
            }.value
        }

        enum HeapStrategy: CaseIterable {
            case dijkstra, uniform, star
        }

        enum Callback: CaseIterable {
            case goal, vertexExamined, edgeRelaxed
        }

        @Test(arguments: HeapStrategy.allCases, Callback.allCases)
        func interruptedLookupSkipsCallback(strategy: HeapStrategy, callback: Callback) async throws {
            try await Task {
                typealias Input = InlineGraph<Vertex, SimpleEdge<Vertex>>
                let source = Vertex()
                let target = Vertex()
                let excluded = Vertex()
                let input = Input(edges: [(source, target), (source, excluded)])
                let graph = try input.withTaskCancellation { $0 }
                func allows(_: Vertex, destination: Vertex) -> Bool {
                    // Arm the target before its label lookup or, once queued, before extraction.
                    let trigger = callback == .edgeRelaxed ? target : excluded
                    if destination === trigger {
                        target.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                    return destination !== excluded
                }
                func check<A: ShortestDistanceAlgorithm>(_ algorithm: A) where A.Graph == CancellableGraphView<Input>, A.Distance == UInt {
                    var goals: [Vertex] = []
                    var sawEvent = false
                    let observation = AlgorithmObservation<A.Event> { _ in
                        sawEvent = true
                        #expect(!Task.isCancelled)
                    }
                    let distance = algorithm.shortestDistance(
                        from: source,
                        until: { vertex in
                            goals.append(vertex)
                            return vertex === target
                        },
                        in: graph,
                        observation: callback == .goal ? nil : observation
                    )
                    #expect(Task.isCancelled)
                    #expect(distance == nil)
                    #expect(sawEvent == (callback != .goal))
                    #expect(goals == (callback == .edgeRelaxed ? [] : [source]))
                }
                switch strategy {
                    case .dijkstra: check(.dijkstra(weight: .unit).allowingTraversal(allows))
                    case .uniform: check(.uniformCostSearch(weight: .unit).allowingTraversal(allows))
                    case .star: check(.aStar(weight: .unit, heuristic: .uniform(0)).allowingTraversal(allows))
                }
            }.value
        }
    }
#endif
