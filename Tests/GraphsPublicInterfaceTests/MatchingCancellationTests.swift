#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct MatchingCancellationTests {
        enum Method: CaseIterable, Sendable {
            case hopcroftKarp, hungarian
        }

        private final class Vertex: Hashable {
            var onHash: (() -> Void)?
            var lateHashes = 0

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }

            func hash(into hasher: inout Hasher) {
                if Task.isCancelled {
                    lateHashes += 1
                } else {
                    onHash?()
                }
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private struct InterruptingPartners: MutablePropertyMap {
            var values: [Vertex: Vertex] = [:]
            let shouldCancel: () -> Bool

            subscript(vertex: Vertex) -> Vertex? {
                get {
                    let partner = values[vertex]
                    if partner != nil && shouldCancel() { withUnsafeCurrentTask { $0?.cancel() } }
                    return partner
                }
                set { values[vertex] = newValue }
            }
        }

        @Test func cancelledLayerReadDoesNotHashTheReturnedPartner() async throws {
            try await Task {
                let a = Vertex()
                let b = Vertex()
                let x = Vertex()
                let y = Vertex()
                // The second phase follows x back to a to free it for b.
                let graph = InlineGraph(edges: [(a, x), (a, y), (b, x)])
                let jobs = try #require(graph.bipartiteView(partition: { $0 === a || $0 === b ? .left : .right }))
                let view = try jobs.withTaskCancellation { $0 }
                var rerouting = false
                var partners = InterruptingPartners { rerouting }
                let count = view.maximumMatching(
                    storingPartnersIn: &partners,
                    using: .hopcroftKarp().observing { event in
                        if case .iterationStarted(2) = event { rerouting = true }
                    }
                )
                #expect(Task.isCancelled && count == 0)
                #expect(a.lateHashes == 0)
            }.value
        }

        @Test(arguments: Method.allCases)
        func cancellationStopsResultIndexing(_ method: Method) async throws {
            // Arm the probe after choosing the pair. Include the isolated vertex when
            // building the partner index and splitting the matched and unmatched sets.
            func solve(stoppingAt stop: Int?) throws -> Int {
                let left = Vertex()
                let right = Vertex()
                let isolated = Vertex()
                let graph = InlineGraph(vertices: [left, right, isolated], edges: [(left, right)])
                let jobs = try #require(graph.bipartiteView(partition: { $0 === left ? .left : .right }))
                let view = try jobs.withTaskCancellation { $0 }
                var hashes = 0
                func pathCompleted() {
                    if stop == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                    for vertex in [left, right, isolated] {
                        vertex.onHash = {
                            hashes += 1
                            if hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    }
                }
                let count: Int
                switch method {
                    case .hopcroftKarp:
                        count =
                            view.maximumMatching(
                                using: .hopcroftKarp().observing { event in
                                    if case .matchingUpdated = event { pathCompleted() }
                                }
                            ).matchingSize
                    case .hungarian:
                        count =
                            view.maximumMatching(
                                using: .hungarian(minimizing: .uniform(1)).observing { event in
                                    if case .alternatingPathFound = event { pathCompleted() }
                                }
                            ).matchingSize
                }
                #expect(count == (Task.isCancelled ? 0 : 1))
                #expect(left.lateHashes == 0 && right.lateHashes == 0 && isolated.lateHashes == 0)
                return hashes
            }

            let hashes = try solve(stoppingAt: nil)
            #expect(hashes > 0)
            for stop in 0 ... hashes {
                try await Task {
                    _ = try solve(stoppingAt: stop)
                    #expect(Task.isCancelled)
                }.value
            }
        }

        private struct Partners: MutablePropertyMap {
            var values: [Int: Int] = [:]
            let step: () -> Void
            subscript(vertex: Int) -> Int? {
                get {
                    step()
                    return values[vertex]
                }
                set {
                    step()
                    values[vertex] = newValue
                }
            }
        }

        private static func jobs() -> BipartiteGraphView<InlineGraph<Int, SimpleEdge<Int>>> {
            let graph = InlineGraph(edges: [(0, 2), (0, 3), (2, 1)])
            return graph.bipartiteView(partition: { $0 < 2 ? .left : .right })!
        }

        // Include cost lookups and all partner map accesses, including during reassignment.
        private static func run<G: BipartiteGraph & VertexListGraph & IncidenceGraph<Int, SimpleEdge<Int>>>(
            _ method: Method,
            in graph: G,
            step: @escaping () -> Void
        ) -> Int {
            var partners = Partners(step: step)
            switch method {
                case .hopcroftKarp:
                    return graph.maximumMatching(storingPartnersIn: &partners, using: .hopcroftKarp().observing { _ in step() })
                case .hungarian:
                    let cost = CostDefinition<G, Int>.edge { _ in
                        step()
                        return 1
                    }
                    return graph.maximumMatching(storingPartnersIn: &partners, using: .hungarian(minimizing: cost).observing { _ in step() })
            }
        }

        @Test(arguments: Method.allCases)
        func cancellationStopsAtEachCallback(_ method: Method) async {
            var callbacks = 0
            let count = Self.run(method, in: Self.jobs()) { callbacks += 1 }
            #expect(count == 2 && callbacks > 0)

            for stop in 0 ..< callbacks {
                await Task {
                    var steps = 0
                    let result = try? Self.jobs().withTaskCancellation { graph in
                        let count = Self.run(method, in: graph) {
                            steps += 1
                            if steps == stop + 1 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        #expect(count == 0)
                        return count
                    }
                    #expect(result == nil)
                    #expect(steps == stop + 1, "cancelled at callback \(stop + 1)")
                }.value
            }
        }

        @Test(arguments: Method.allCases)
        func plainGraphMatchesToCompletion(_ method: Method) async {
            await Task {
                withUnsafeCurrentTask { $0?.cancel() }
                let count = Self.run(method, in: Self.jobs()) {}
                #expect(count == 2)
            }.value
        }

        // The triangle contracts before the second augmentation. The self-loop
        // leaves an unmatched vertex whose stale partner must be cleared.
        private static func oddCycle() -> InlineGraph<Int, SimpleEdge<Int>> {
            InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 1), (4, 4)])
        }

        private static func blossom<G: VertexListGraph & IncidenceGraph<Int, SimpleEdge<Int>>>(
            in graph: G,
            storingPartners: Bool,
            step: @escaping () -> Void
        ) -> Int {
            let strategy = EdmondsBlossom<G>().observing { _ in step() }
            if storingPartners {
                var partners = Partners(step: step)
                return graph.maximumMatching(storingPartnersIn: &partners, using: strategy)
            }
            return graph.maximumMatching(using: strategy).matchingSize
        }

        @Test(arguments: [false, true])
        func blossomStopsAtEachEventAndWrite(storingPartners: Bool) async {
            var callbacks = 0
            let count = Self.blossom(in: Self.oddCycle(), storingPartners: storingPartners) { callbacks += 1 }
            #expect(count == 2 && callbacks > 0)

            for stop in 1 ... callbacks {
                await Task {
                    var steps = 0
                    let result = try? Self.oddCycle().withTaskCancellation { graph in
                        let size = Self.blossom(in: graph, storingPartners: storingPartners) {
                            steps += 1
                            if steps == stop { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                        #expect(size == 0)
                        return size
                    }
                    #expect(result == nil)
                    #expect(steps == stop, "cancelled at callback \(stop)")
                    let complete = Self.blossom(in: Self.oddCycle(), storingPartners: storingPartners) {}
                    #expect(complete == 2)
                }.value
            }
        }
    }
#endif
