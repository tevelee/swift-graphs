#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import Graphs
    import Testing

    struct BinaryStorageTests {
        private enum Label: EdgeProperty { static let defaultValue = "" }

        @Test func cachingPreservesBinaryOrderOnHydrationAndOrdinaryInsertion() throws {
            var store = BinaryEdgeStore<Int>()
            let right = store.setChild(of: 0, at: .right, to: 2)
            let first = try #require(right).edge
            var cached = store.cacheInOutEdges()
            let left = cached.addEdge(from: 0, to: 1)
            #expect(Array(cached.outgoingEdges(of: 0)) == [left, first])
            let rebuilt = cached.base.cacheInOutEdges()
            #expect(Array(rebuilt.outgoingEdges(of: 0)) == [left, first])
            #expect(rebuilt.inDegree(of: 1) == 1)
            #expect(rebuilt.inDegree(of: 2) == 1)
        }

        @Test func hydrationFillsBothChildSlotsAfterSeeingAnIncomingEdge() throws {
            var store = BinaryEdgeStore<Int>()
            let root = store.addEdge(from: 0, to: 1)
            let insertion = store.setChild(of: 1, at: .right, to: 2)
            let right = try #require(insertion).edge
            let left = store.addEdge(from: 1, to: 3)
            let cache = store.cacheInOutEdges()

            #expect(Array(cache.incomingEdges(of: 1)) == [root])
            #expect(Array(cache.outgoingEdges(of: 1)) == [left, right])
            #expect(Array(cache.incomingEdges(of: 2)) == [right])
            #expect(Array(cache.incomingEdges(of: 3)) == [left])
            #expect(Array(cache.edges()) == [root, right, left])
        }

        @Test func genericWrappingPreservesBinaryOrderAfterChangingTheBase() throws {
            func index<S: EdgeStorage>(_ store: S) -> CacheInOutEdges<S> {
                store.cacheInOutEdges()
            }

            var cached = index(BinaryEdgeStore<Int>())
            let insertion = cached.base.setChild(of: 0, at: .right, to: 2)
            let right = try #require(insertion).edge
            let left = cached.addEdge(from: 0, to: 1)
            #expect(Array(cached.outgoingEdges(of: 0)) == [left, right])
            #expect(Array(cached.incomingEdges(of: 2)) == [right])
            #expect(cached.outgoingEdges(of: 2).isEmpty)
        }

        @Test func explicitPositionsSurviveReplacementAndRejectedChildren() throws {
            func exercise<S: BinaryEdgeStorage>(_ storage: S) throws where S.Vertex == OrderedVertexStorage.Vertex {
                var graph = StorageBackedAdjacencyList(edgeStorage: storage)
                let parent = graph.addVertex()
                let left = graph.addVertex()
                let right = graph.addVertex()
                let replacement = graph.addVertex()
                let missing = graph.addVertex()
                graph.remove(vertex: missing)

                let first = graph.setRightNeighbor(of: parent, to: right)
                let previous = try #require(first)
                graph[previous][Label.self] = "original"
                #expect(graph.rightEdge(of: parent) == previous)
                #expect(graph.leftEdge(of: parent) == nil)
                #expect(graph.traverse(from: parent, using: .dfs(order: .inorder)).vertices == [parent, right])

                let rejected = graph.setRightNeighbor(of: parent, to: missing)
                #expect(rejected == nil)
                #expect(graph.rightEdge(of: parent) == previous)
                #expect(graph[previous][Label.self] == "original")

                graph.setRightNeighbor(of: parent, to: replacement)
                #expect(graph.inDegree(of: right) == 0)
                #expect(graph[previous][Label.self].isEmpty)
                #expect(graph.rightNeighbor(of: parent) == replacement)
                #expect(graph.leftEdge(of: parent) == nil)
                graph.setLeftNeighbor(of: parent, to: left)
                #expect(graph.traverse(from: parent, using: .dfs(order: .inorder)).vertices == [left, parent, replacement])

                graph.setLeftNeighbor(of: parent, to: right)
                #expect(graph.inDegree(of: left) == 0)
                #expect(graph.rightNeighbor(of: parent) == replacement)
                graph.remove(vertex: replacement)
                #expect(graph.leftNeighbor(of: parent) == right)
                #expect(graph.rightEdge(of: parent) == nil)
                #expect(graph.edgeCount == 1)
                #expect(graph.traverse(from: parent, using: .dfs(order: .inorder)).vertices == [right, parent])
            }
            try exercise(BinaryEdgeStore())
            try exercise(BinaryEdgeStore().cacheInOutEdges())
        }
    }
#endif
