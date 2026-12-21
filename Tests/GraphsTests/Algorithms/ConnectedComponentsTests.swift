#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @testable import Graphs
    import Testing

    struct ConnectedComponentsTests {

        @Test func partitionIndicesPreserveEmptyGroupsAndTheLastAssignment() {
            let groups = [[5, 6], [], [6, 8]]
            let expected = [5: 0, 6: 2, 8: 2]
            #expect(ConnectedComponentsResult(components: groups).vertexToComponent == expected)
            #expect(StronglyConnectedComponentsResult(components: groups).vertexToComponent == expected)
            #expect(CommunityDetectionResult(communities: groups).vertexToCommunity == expected)
        }

        @Test func incomingEdgeJoinsBothVerticesInOneWeakComponent() {
            var graph = AdjacencyList()
            let sink = graph.addVertex()
            let source = graph.addVertex()
            graph.addEdge(from: source, to: sink)

            #expect(graph.connectedComponents().components.map(Set.init) == [Set([source, sink])])
        }

        @Test func componentVisitsAgreeWithLabelsAcrossIncomingAndParallelEdges() {
            typealias Roads = InlineGraph<Int, SimpleEdge<Int>>
            let graph = Roads(vertices: 0 ..< 5) { vertex in [[Int](), [0, 0], [1], [], [4]][vertex] }
            var labels = DictionaryPropertyMap<Int, Int?>(defaultValue: 99)
            let count = graph.labelWeaklyConnectedComponents(storingIn: &labels)
            var examined: [SimpleEdge<Int>] = []
            var completed: [[Int]] = []
            typealias Cases = DFSConnectedComponents<Roads>.EventCases
            let dfs = DFSConnectedComponents(on: graph)
                .observing(Cases.edgeExamined) { examined.append($0) }
                .observing(Cases.componentFinished) { completed.append($0) }
            let result = graph.connectedComponents(using: dfs)
            #expect(count == 3)
            #expect(result.components == [[0, 1, 2], [3], [4]])
            #expect(completed == result.components)
            #expect(examined.count == 7)
            for (index, vertices) in completed.enumerated() {
                #expect(vertices.allSatisfy { labels[$0] == index })
            }
        }

        // MARK: - Core Behavior

        /// Union–find grouped vertices in a dictionary keyed by root and listed the groups in dictionary
        /// order, which follows storage addresses, so the same call ordered its components differently from
        /// call to call. Components are listed by their first vertex, each in vertex-list order.
        @Test func unionFindListsComponentsByTheirFirstVertex() {
            var graph = AdjacencyList()
            let v = (0 ..< 12).map { _ in graph.addVertex() }
            for (a, b) in [(11, 3), (7, 0), (3, 5), (9, 8), (4, 4)] {
                graph.addEdge(from: v[a], to: v[b])
            }
            let expected = [[0, 7], [1], [2], [3, 5, 11], [4], [6], [8, 9], [10]].map { $0.map { v[$0] } }
            var ballast: [Set<Int>] = []
            for size in 1 ... 10 {
                ballast.append(Set(0 ..< size % 13 + 1))
                #expect(graph.connectedComponents(using: .unionFind()).components == expected)
            }
            #expect(ballast.count == 10)
        }

        struct Fixture: Sendable, CustomStringConvertible {
            let description: String
            let edges: [(Int, Int)]
            let groups: [[Int]]

            static let examples: [Fixture] = [
                Fixture(description: "empty", edges: [], groups: []),
                Fixture(description: "singleton", edges: [], groups: [[0]]),
                Fixture(description: "loop", edges: [(0, 0)], groups: [[0]]),
                Fixture(description: "loop and isolate", edges: [(0, 0)], groups: [[0], [1]]),
                Fixture(description: "one edge", edges: [(0, 1)], groups: [[0, 1]]),
                Fixture(description: "path", edges: [(0, 1), (1, 2)], groups: [[0, 1, 2]]),
                Fixture(description: "two pairs", edges: [(0, 1), (2, 3)], groups: [[0, 1], [2, 3]]),
                Fixture(description: "interleaved pairs", edges: [(2, 0), (3, 1)], groups: [[0, 2], [1, 3]]),
                Fixture(description: "pair and isolate", edges: [(0, 1), (1, 0)], groups: [[0, 1], [2]]),
                Fixture(
                    description: "two reciprocal pairs and isolate",
                    edges: [(0, 1), (1, 0), (2, 3), (3, 2)],
                    groups: [[0, 1], [2, 3], [4]]
                ),
                Fixture(
                    description: "three sizes",
                    edges: [(0, 1), (1, 2), (3, 4)],
                    groups: [[0, 1, 2], [3, 4], [5]]
                ),
                Fixture(
                    description: "parallel edges in both directions",
                    edges: [(0, 1), (0, 1), (1, 0), (1, 0)],
                    groups: [[0, 1]]
                ),
            ]
        }

        enum Strategy: CaseIterable, Sendable {
            case dfs, unionFind
        }

        @Test(arguments: Fixture.examples, Strategy.allCases)
        func weakPartitionsAndLookups(fixture: Fixture, strategy: Strategy) {
            func check<G: TestablePropertyGraph>(_ graph: inout G, _ backend: String)
            where
                G.VertexProperties == VertexPropertyValues, G.EdgeProperties == EdgePropertyValues,
                G.VertexDescriptor: Hashable
            {
                let vertices = fixture.groups.joined().map { _ in graph.addVertex() }
                for (from, to) in fixture.edges {
                    graph.addEdge(from: vertices[from], to: vertices[to])
                }

                let direct: ConnectedComponentsResult<G.VertexDescriptor>
                let repeated: ConnectedComponentsResult<G.VertexDescriptor>
                let result: ConnectedComponentsResult<G.VertexDescriptor>
                switch strategy {
                    case .dfs:
                        let dfs = DFSConnectedComponents(on: graph)
                        direct = dfs.connectedComponents(observation: nil)
                        repeated = dfs.connectedComponents(observation: nil)
                        result = graph.connectedComponents(using: .dfs())
                    case .unionFind:
                        let unionFind = UnionFindConnectedComponents(on: graph)
                        direct = unionFind.connectedComponents(observation: nil)
                        repeated = unionFind.connectedComponents(observation: nil)
                        result = graph.connectedComponents(using: .unionFind())
                }

                // Compare membership independently of traversal order. Also check
                // multiplicity so a repeated vertex cannot disappear into a set.
                let expected = Set(fixture.groups.map { group in Set(group.map { vertices[$0] }) })
                for partition in [direct, repeated, result] {
                    let actual = partition.components
                    #expect(partition.componentCount == expected.count, "\(backend)")
                    #expect(actual.joined().count == vertices.count, "\(backend)")
                    let membership = Set(actual.map { Set($0) })
                    #expect(membership == expected, "\(backend)")
                }

                for (index, group) in result.components.enumerated() {
                    for vertex in group {
                        #expect(result.componentIndex(for: vertex) == index, "\(backend)")
                        #expect(result.component(containing: vertex) == group, "\(backend)")
                        for other in vertices {
                            #expect(result.areInSameComponent(vertex, other) == group.contains(other), "\(backend)")
                        }
                    }
                }
            }

            var g1 = AdjacencyList()
            check(&g1, "default")
            var g4 = AdjacencyMatrix()
            check(&g4, "Matrix")
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                var g2 = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage().cacheInOutEdges())
                check(&g2, "CSR")
                var g3 = StorageBackedAdjacencyList(edgeStorage: COOEdgeStorage().cacheInOutEdges())
                check(&g3, "COO")
            #endif
        }

        // MARK: - Observation Support

        @Test func dfsComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            graph.addEdge(
                from: graph.addVertex { $0.label = "A" },
                to: graph.addVertex { $0.label = "B" }
            )

            var discovered1 = 0
            var discovered2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var components1 = 0
            var components2 = 0

            typealias Cases = DFSConnectedComponents<AdjacencyList>.EventCases
            let observed = DFSConnectedComponents(on: graph)
                .observing(Cases.vertexDiscovered) { _ in discovered1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.componentFinished) { _ in components1 += 1 }
                .observing(Cases.vertexDiscovered) { _ in discovered2 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.componentFinished) { _ in components2 += 1 }
            _ = graph.connectedComponents(using: observed)

            #expect(discovered1 == 2, "vertexDiscovered fires for both A and B")
            #expect(discovered2 == 2)
            #expect(examEdge1 >= 1, "edgeExamined fires for the A→B edge")
            #expect(examEdge2 >= 1)
            #expect(components1 == 1, "A and B form one component")
            #expect(components2 == 1)
            #expect(discovered1 == discovered2)
            #expect(examEdge1 == examEdge2)
            #expect(components1 == components2)
        }

        @Test func unionFindComposedObservationsReceiveAllEvents() {
            var graph = AdjacencyList()
            graph.addEdge(
                from: graph.addVertex { $0.label = "A" },
                to: graph.addVertex { $0.label = "B" }
            )

            var discovered1 = 0
            var discovered2 = 0
            var examEdge1 = 0
            var examEdge2 = 0
            var components1 = 0
            var components2 = 0

            typealias Cases = UnionFindConnectedComponents<AdjacencyList>.EventCases
            let observed = UnionFindConnectedComponents(on: graph)
                .observing(Cases.vertexDiscovered) { _ in discovered1 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge1 += 1 }
                .observing(Cases.componentFinished) { _ in components1 += 1 }
                .observing(Cases.vertexDiscovered) { _ in discovered2 += 1 }
                .observing(Cases.edgeExamined) { _ in examEdge2 += 1 }
                .observing(Cases.componentFinished) { _ in components2 += 1 }
            _ = graph.connectedComponents(using: observed)

            #expect(discovered1 == 2, "vertexDiscovered fires for both A and B")
            #expect(discovered2 == 2)
            #expect(examEdge1 >= 1, "edgeExamined fires for the A→B edge")
            #expect(examEdge2 >= 1)
            #expect(components1 == 1, "A and B form one component")
            #expect(components2 == 1)
            #expect(discovered1 == discovered2)
            #expect(examEdge1 == examEdge2)
            #expect(components1 == components2)
        }

        /// `connectedComponents()` no-argument convenience uses DFS internally.
        @Test func noArgConvenienceUsesDefaultAlgorithm() {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            let b = graph.addVertex { $0.label = "B" }
            let c = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let result = graph.connectedComponents()  // no algorithm parameter — exercises the default
            #expect(result.componentCount == 2, "graph has 2 components: {a,b} and {c}")
            #expect(result.areInSameComponent(a, b))
            #expect(!result.areInSameComponent(a, c))
        }

        /// `ConnectedComponentsResult` is `Equatable` — two identical runs must be equal.
        @Test func resultEquatableConformance() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let r1 = graph.connectedComponents(using: .dfs())
            let r2 = graph.connectedComponents(using: .dfs())
            #expect(r1 == r2, "Two DFS runs on the same graph must produce equal results")
            // Also verify inequality when graphs differ
            var graph2 = AdjacencyList()
            _ = graph2.addVertex()
            _ = graph2.addVertex()
            let r3 = graph2.connectedComponents(using: .dfs())
            #expect(r1 != r3, "Results from different graphs must differ")
        }

        /// `ConnectedComponentsResult` is `Hashable` — can be stored in a `Set`.
        @Test func resultHashableConformance() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: a)

            let result = graph.connectedComponents(using: .dfs())
            var seen: Set<ConnectedComponentsResult<AdjacencyList.VertexDescriptor>> = []
            seen.insert(result)
            seen.insert(result)
            #expect(seen.count == 1, "Inserting the same result twice must yield a set of size 1")
        }
    }
#endif
