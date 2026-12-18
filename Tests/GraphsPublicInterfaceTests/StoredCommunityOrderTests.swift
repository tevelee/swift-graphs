#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct StoredCommunityOrderTests {
        private final class Counter {
            var hashes = 0
        }

        private struct Key: Hashable {
            let id: Int
            let counter: Counter

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                counter.hashes += 1
                hasher.combine(id)
            }
        }

        private typealias Input = KeyedGraph<Key, Int, Int>

        private struct Direct: VertexOrderingAlgorithm {
            func orderVertices(in graph: Input, observation: AlgorithmObservation<Int>?) -> [Key] {
                SmallestLastVertexOrderingAlgorithm<Input>().orderVertices(in: graph)
            }
        }

        @Test func smallestLastReusesTheStoredVertexIndex() {
            let counter = Counter()
            let graph = Input(vertices: 0 ..< 128) { Key(id: $0, counter: counter) }

            counter.hashes = 0
            let expected = graph.detectCommunities(using: .louvain().ordered(using: Direct()))
            let direct = counter.hashes
            counter.hashes = 0
            let actual = graph.detectCommunities(using: .louvain().ordered(using: .smallestLastVertex()))
            let builtIn = counter.hashes

            #expect(actual.communities == expected.communities)
            #expect(builtIn <= direct)
        }

        private final class Once: VertexStorage {
            var members = [2, 0, 3, 1]
            var listings = 0

            func vertices() -> [Int] {
                listings += 1
                return listings == 1 ? members : []
            }

            var vertexCount: Int { members.count }
            func contains(_ vertex: Int) -> Bool { members.contains(vertex) }
            func remove(vertex: Int) { members.removeAll { $0 == vertex } }
            func addVertex() -> Int {
                let next = (members.max() ?? -1) + 1
                members.append(next)
                return next
            }
        }

        @Test func cachedEdgesAloneDoNotAllowAnotherListing() {
            let storage = Once()
            var graph = StorageBackedAdjacencyList(
                vertexStorage: storage,
                edgeStorage: OrderedEdgeStorage<Int>().cacheInOutEdges(),
                vertexPropertyStorage: DictionaryPropertyMap(defaultValue: VertexPropertyValues()),
                edgePropertyStorage: DictionaryPropertyMap(defaultValue: EdgePropertyValues())
            )
            for (a, b) in [(2, 0), (0, 2), (3, 1), (1, 3)] {
                graph.addEdge(from: a, to: b)
            }
            var moves: [Int] = []
            let result = graph.detectCommunities(
                using: .louvain().ordered(using: .sorted(by: <)).observing { event in
                    if case .vertexMoved(let vertex, _) = event { moves.append(vertex) }
                }
            )
            #expect(storage.listings == 1)
            #expect(moves == [0, 1])
            #expect(result.communities == [[2, 0], [3, 1]])
        }
    }
#endif
