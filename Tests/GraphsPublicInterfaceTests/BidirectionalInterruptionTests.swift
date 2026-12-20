#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct BidirectionalInterruptionTests {
        @Test func breadthFirstJoinRestoresForwardEdgeOrder() {
            let graph = Network()
            let path = graph.shortestPath(from: 0, to: 3, using: .bidirectionalBFS())
            #expect(path?.vertices == [0, 1, 2, 3])
            #expect(path?.edges == [0, 2, 3])
        }

        @Test func breadthFirstJoinUsesOnlyEndpointsReadDuringExpansion() {
            let graph = Network()
            graph.arcs.append((0, 5, 1))
            let path = graph.shortestPath(from: 0, to: 3, using: .bidirectionalBFS())
            #expect(path?.vertices == [0, 1, 2, 3])
            #expect(path?.edges == [0, 2, 3])
            #expect(graph.log.contains("out 0"))
            #expect(graph.log.contains("in 3"))
            let endpoints = graph.log.filter { $0.hasPrefix("source ") || $0.hasPrefix("destination ") }
            #expect(endpoints.count == graph.pulled)
        }

        private final class Key: Hashable {
            var stopOnHash = false
            var stopOnEquality = false

            static func == (lhs: Key, rhs: Key) -> Bool {
                if lhs.stopOnEquality { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs === rhs
            }
            func hash(into hasher: inout Hasher) {
                if stopOnHash { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test(arguments: [1, 2])
        func cancelledLabelReadDoesNotAnnounceARelaxation(stop: Int) async throws {
            try await Task {
                let start = Key()
                let end = Key()
                let input = WeightedGraph<Key, UInt> {
                    (start, end, 1)
                    (start, end, 1)
                }
                var costs = 0
                let graph = try input.withTaskCancellation { $0 }
                let search = BidirectionalDijkstra(
                    on: graph,
                    edgeWeight: .init { _, _ in
                        costs += 1
                        if costs == stop {
                            start.stopOnHash = true
                            end.stopOnHash = true
                        }
                        return UInt(1)
                    }
                )
                var eventsAfterStop = 0
                let result = search.shortestPath(
                    from: start,
                    to: end,
                    observation: .init { _ in
                        if Task.isCancelled { eventsAfterStop += 1 }
                    }
                )
                #expect(Task.isCancelled)
                #expect(costs == stop)
                #expect(eventsAfterStop == 0)
                #expect(result.path == nil)
                #expect(result.meetingVertex == nil)
                #expect(result.totalDistance == .infinite)
            }.value
        }

        @Test func cancelledEqualityCannotProduceAnEmptyRoute() async throws {
            try await Task {
                let start = Key()
                let input = WeightedGraph<Key, UInt>(vertices: [start]) {}
                let graph = try input.withTaskCancellation { $0 }
                start.stopOnEquality = true
                #expect(graph.shortestPath(from: start, to: start, using: .bidirectionalBFS()) == nil)
                #expect(Task.isCancelled)
                #expect(input.shortestPath(from: start, to: start, using: .bidirectionalBFS())?.vertices.count == 1)
            }.value
        }

        private final class Network: BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var arcs = [(0, 1, 3), (0, 1, 4), (1, 2, 2), (2, 3, 2), (3, 2, 1)]
            var pulled = 0
            var log: [String] = []
            let stop: Int?

            init(stop: Int? = nil) { self.stop = stop }

            func record(_ action: String) {
                log.append(action)
                if log.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
            }

            func row(_ edges: [Int]) -> AnyIterator<Int> {
                var iterator = edges.makeIterator()
                return AnyIterator {
                    self.record("next")
                    guard let edge = iterator.next() else { return nil }
                    self.pulled += 1
                    return edge
                }
            }

            func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
                record("out \(vertex)")
                return row(arcs.indices.filter { arcs[$0].0 == vertex })
            }

            func incomingEdges(of vertex: Int) -> AnyIterator<Int> {
                record("in \(vertex)")
                return row(arcs.indices.filter { arcs[$0].1 == vertex })
            }

            func outDegree(of vertex: Int) -> Int { arcs.filter { $0.0 == vertex }.count }
            func inDegree(of vertex: Int) -> Int { arcs.filter { $0.1 == vertex }.count }

            func source(of edge: Int) -> Int? {
                record("source \(edge)")
                return arcs[edge].0
            }

            func destination(of edge: Int) -> Int? {
                record("destination \(edge)")
                return arcs[edge].1
            }
        }

        private struct Toll: NonnegativeWeight {
            let network: Network
            let edge: Int

            var distance: Int {
                network.record("distance \(edge)")
                return network.arcs[edge].2
            }
        }

        private typealias Search = BidirectionalDijkstra<CancellableGraphView<Network>, Toll>

        private static func run(_ network: Network, to target: Int) throws -> Search.Result {
            try network.withTaskCancellation { graph in
                let weight = CostDefinition<CancellableGraphView<Network>, Toll> { edge, _ in
                    network.record("weight \(edge)")
                    return Toll(network: network, edge: edge)
                }
                let result = Search(on: graph, edgeWeight: weight).shortestPath(
                    from: 0,
                    to: target,
                    observation: .init { event in
                        switch event {
                            case .vertexExamined(let visit): network.record("visit \(visit.vertex)")
                            case .edgeExamined(let visit): network.record("edge \(visit.edge)")
                            case .edgeRelaxed(let update): network.record("relax \(update.edge)")
                            case .edgeNotRelaxed(let visit): network.record("skip \(visit.edge)")
                            case .meetingFound(let meeting): network.record("meet \(meeting.vertex)")
                        }
                    }
                )
                if Task.isCancelled {
                    #expect(result.path == nil)
                    #expect(result.meetingVertex == nil)
                    #expect(result.totalDistance == .infinite)
                }
                return result
            }
        }

        @Test func joiningTheSearchesNeedsNoFurtherEndpointLookups() throws {
            let network = Network()
            let result = try Self.run(network, to: 3)
            #expect(result.path?.edges == [0, 2, 3])
            let endpoints = network.log.filter { $0.hasPrefix("source ") || $0.hasPrefix("destination ") }
            let examined = network.log.filter { $0.hasPrefix("edge ") }
            #expect(endpoints.count == examined.count)
        }

        @Test func zeroEdgeRouteNeedsNoRowOrCost() throws {
            let network = Network()
            let result = try Self.run(network, to: 0)
            #expect(result.path?.vertices == [0])
            #expect(result.path?.edges.isEmpty == true)
            #expect(result.meetingVertex == 0)
            #expect(result.totalDistance == .finite(0))
            #expect(network.log == ["visit 0", "meet 0"])
        }

        @Test(arguments: [0, 3, 4])
        func cancellationStopsBothDirectionsAtEveryCallback(target: Int) async throws {
            let control = Network()
            let result = try Self.run(control, to: target)
            if target == 3 {
                #expect(result.path?.vertices == [0, 1, 2, 3])
                #expect(result.path?.edges == [0, 2, 3])
                #expect(result.totalDistance == .finite(7))
                #expect(control.log.contains("in 3"))
                #expect(control.log.contains("out 0"))
                #expect(control.log.contains("skip 1"))
            }
            if target == 4 { #expect(result.path == nil) }
            let expected = control.log
            for stop in 1 ... expected.count {
                await Task {
                    let network = Network(stop: stop)
                    let completed = try? Self.run(network, to: target)
                    #expect(completed == nil)
                    #expect(network.log == Array(expected.prefix(stop)), "cancelled at \(stop)")
                }.value
            }
        }

        @Test func ordinaryGraphsStillFinishInACancelledTask() async {
            await Task {
                let graph = Network()
                let weight = CostDefinition<Network, UInt> { edge, graph in UInt(graph.arcs[edge].2) }
                withUnsafeCurrentTask { $0?.cancel() }
                let path = graph.shortestPath(from: 0, to: 3, using: .bidirectionalDijkstra(weight: weight))
                #expect(path?.edges == [0, 2, 3])
            }.value
        }
    }
#endif
