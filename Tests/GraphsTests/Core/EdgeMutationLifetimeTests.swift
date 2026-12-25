import OrderedCollections
import Testing

@testable import Graphs

struct EdgeMutationLifetimeTests {
    @Test(arguments: [1, 128, 129])
    func droppingAQueriedRowReleasesItsEndpointPrefixAndEdges(width: Int) {
        let policy = GraphCancellation(enabled: false)
        weak var endpoint: ReferenceVertex?
        weak var edge: LifetimeValue?
        do {
            let references = RowEndpoints<ReferenceVertex, Int>(Array(0 ..< width))
            let integers = RowEndpoints<Int, LifetimeValue>(Array(repeating: LifetimeValue(), count: width))
            edge = integers.row.first
            #expect(integers.firstMatch(at: 1, cancellation: policy, endpoint: { _ in 1 }) != nil)
            let match = references.firstMatch(at: ReferenceVertex(), cancellation: policy) { _ in
                let vertex = ReferenceVertex()
                endpoint = vertex
                return vertex
            }
            #expect(match == nil)
            withExtendedLifetime((references, integers)) {
                #expect(endpoint != nil)
                #expect(edge != nil)
            }
        }
        #expect(endpoint == nil)
        #expect(edge == nil)
    }

    @Test func propertyMapRemovalOnlyEvaluatesFallbackWhenNeeded() {
        var fallbackEvaluations = 0
        func fallback() -> String {
            fallbackEvaluations += 1
            return "fallback"
        }
        var removable = DictionaryPropertyMap<Int, String>(defaultValue: "default")
        removable[0] = "stored"
        removable.removeValue(forKey: 0, defaultValue: fallback())
        removable.removeValue(forKey: 1, defaultValue: fallback())
        #expect(removable[0] == "default")
        #expect(fallbackEvaluations == 0)

        var legacy = LegacyPropertyMap<Int, String>(defaultValue: "default")
        legacy[0] = "stored"
        legacy.removeValue(forKey: 0, defaultValue: fallback())
        #expect(legacy[0] == "fallback")
        #expect(fallbackEvaluations == 1)
    }

    @Test func orderedIncidencesMatchFilteringAtEveryPrefix() {
        var storage = OrderedEdgeStorage<Int>()
        for count in 0 ... 33 {
            for vertex in 0 ... 4 {
                let outgoing = storage.edges().filter { storage.endpoints(of: $0)?.source == vertex }
                let incoming = storage.edges().filter { storage.endpoints(of: $0)?.destination == vertex }
                #expect(storage.outgoingEdges(of: vertex) == outgoing)
                #expect(storage.incomingEdges(of: vertex) == incoming)
            }
            _ = storage.addEdge(from: count % 4, to: count < 17 ? 0 : count % 3)
        }
    }

    @Test func orderedIncidencesKeepInsertionOrderAfterRemoval() {
        var storage = OrderedEdgeStorage<Int>()
        let first = storage.addEdge(from: 1, to: 2)
        let removed = storage.addEdge(from: 1, to: 1)
        let incoming = storage.addEdge(from: 3, to: 1)
        let loop = storage.addEdge(from: 1, to: 1)
        let before = storage.outgoingEdges(of: 1)

        storage.remove(edge: removed)
        let parallel = storage.addEdge(from: 1, to: 2)

        #expect(Array(before) == [first, removed, loop])
        #expect(Array(storage.outgoingEdges(of: 1)) == [first, loop, parallel])
        #expect(Array(storage.incomingEdges(of: 1)) == [incoming, loop])
        #expect(Array(storage.incomingEdges(of: 2)) == [first, parallel])
        #expect(storage.outDegree(of: 1) == 3)
        #expect(storage.inDegree(of: 1) == 2)
        #expect(storage.outDegree(of: 2) == 0)
        #expect(storage.inDegree(of: 3) == 0)
    }

    @Test func nestedCachesRemoveAnEdgeAndReturnItsFormerEndpoints() {
        var storage = OrderedEdgeStorage<Int>().indexed().indexed()
        let edge = storage.addEdge(from: 1, to: 2)
        let remaining = storage.addEdge(from: 1, to: 3)
        let removed = storage.removeEdgeWithEndpoints(edge)

        #expect(removed?.source == 1)
        #expect(removed?.destination == 2)
        #expect(storage.removeEdgeWithEndpoints(edge) == nil)
        #expect(storage.edgeCount == 1)
        #expect(Array(storage.outgoingEdges(of: 1)) == [remaining])
        #expect(storage.incomingEdges(of: 2).isEmpty)
        #expect(Array(storage.base.outgoingEdges(of: 1)) == [remaining])
        #expect(storage.base.incomingEdges(of: 2).isEmpty)
    }

    @Test func vertexRetirementReleasesItsCachedDescriptor() {
        var graph = StorageBackedAdjacencyList(
            vertexStorage: ReferenceVertexStorage(),
            edgeStorage: OrderedEdgeStorage<ReferenceVertex>().indexed()
        )
        let source = graph.addVertex()
        weak var retired: ReferenceVertex?
        do {
            let destination = graph.addVertex()
            retired = destination
            graph.addEdge(from: source, to: destination)
            graph.remove(vertex: destination)
        }

        #expect(retired == nil)
        #expect(graph.edgeCount == 0)
        #expect(graph.outDegree(of: source) == 0)
    }

    @Test func removingGraphElementsReleasesTheirPropertyValues() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let edge = graph.addEdge(from: a, to: b)!
        weak var vertexValue: LifetimeValue?
        weak var edgeValue: LifetimeValue?
        do {
            let vertexToken = LifetimeValue()
            let edgeToken = LifetimeValue()
            vertexValue = vertexToken
            edgeValue = edgeToken
            graph[b][LifetimeProperty.self] = vertexToken
            graph[edge][LifetimeProperty.self] = edgeToken
        }

        #expect(vertexValue != nil)
        #expect(edgeValue != nil)
        graph.remove(vertex: b)
        #expect(vertexValue == nil)
        #expect(edgeValue == nil)
    }

    @Test func removingVerticesClearsIncidentPropertiesAndPreservesCopies() {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0.label = "a" }
        let b = graph.addVertex { $0.label = "b" }
        let incoming = graph.addEdge(from: a, to: b) { $0.label = "incoming" }!
        let loop = graph.addEdge(from: b, to: b) { $0.label = "loop" }!
        let original = graph

        graph.remove(vertex: b)

        #expect(graph.edgeCount == 0)
        #expect(graph.outDegree(of: a) == 0)
        #expect(graph.inDegree(of: b) == 0)
        #expect(graph[b].label.isEmpty)
        #expect(graph[incoming].label.isEmpty)
        #expect(graph[loop].label.isEmpty)
        #expect(original.edgeCount == 2)
        #expect(original[b].label == "b")
        #expect(original[incoming].label == "incoming")
        #expect(original[loop].label == "loop")
    }

    @Test func deletingAHubPreservesSurvivorOrderAndProperties() {
        var graph = AdjacencyList()
        let hub = graph.addVertex()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let first = graph.addEdge(from: a, to: b) { $0.label = "first" }!
        let loop = graph.addEdge(from: hub, to: hub) { $0.label = "loop" }!
        for _ in 0 ..< 256 {
            graph.addEdge(from: hub, to: b)
            graph.addEdge(from: a, to: hub)
        }
        let last = graph.addEdge(from: a, to: b) { $0.label = "last" }!
        let incoming = graph.addEdge(from: b, to: hub) { $0.label = "incoming" }!
        let original = graph

        graph.remove(vertex: hub)

        #expect(Array(graph.edges()) == [first, last])
        #expect(Array(graph.outgoingEdges(of: a)) == [first, last])
        #expect(Array(graph.incomingEdges(of: b)) == [first, last])
        #expect(graph.outDegree(of: b) == 0)
        #expect(graph[loop].label.isEmpty)
        #expect(graph[incoming].label.isEmpty)
        #expect(graph[first].label == "first")
        #expect(graph[last].label == "last")
        #expect(original[loop].label == "loop")
        #expect(original.inDegree(of: hub) == 258)
        let next = graph.addEdge(from: b, to: a)!
        #expect(!original.edges().contains(next))
    }

    @Test func hubCompactionSharesUnchangedRowsAndFiltersMixedRowsInOrder() {
        var store = OrderedEdgeStorage<ReferenceVertex>().indexed()
        var properties = DictionaryPropertyMap<OrderedEdgeStorage<ReferenceVertex>.Edge, EdgePropertyValues>(defaultValue: .init())
        let hub = ReferenceVertex()
        let source = ReferenceVertex()
        let destination = ReferenceVertex()
        let untouched = ReferenceVertex()
        let first = store.addEdge(from: source, to: destination)
        for _ in 0 ..< 256 {
            _ = store.addEdge(from: source, to: hub)
            _ = store.addEdge(from: hub, to: destination)
        }
        let last = store.addEdge(from: source, to: destination)
        let loops = (0 ..< 510).map { _ in store.addEdge(from: untouched, to: untouched) }
        let snapshot = store

        untouched.hashCalls = 0
        store.removeIncidentEdges(of: hub, properties: &properties)

        // Indexing a surviving row should not hash its vertex once per parallel edge.
        #expect(untouched.hashCalls < 16)
        #expect(store.outgoingEdges(of: untouched).elementsEqual(loops))
        #expect(store.incomingEdges(of: untouched).elementsEqual(loops))
        #expect(store.outgoingEdges(of: source).elementsEqual([first, last]))
        #expect(store.incomingEdges(of: destination).elementsEqual([first, last]))
        #expect(store.inDegree(of: hub) == 0)
        #expect(store.outDegree(of: hub) == 0)
        #expect(snapshot.outDegree(of: source) == 258)
        #expect(snapshot.inDegree(of: destination) == 258)
        store.remove(edge: loops[0])
        #expect(snapshot.outgoingEdges(of: untouched).elementsEqual(loops))
        #expect(store.incomingEdges(of: untouched).elementsEqual(loops.dropFirst()))
    }

    @Test func deletingParallelEdgesWithTheirHubSkipsRetiredNeighborUpdates() {
        var store = OrderedEdgeStorage<ReferenceVertex>().indexed()
        var properties = DictionaryPropertyMap<OrderedEdgeStorage<ReferenceVertex>.Edge, EdgePropertyValues>(defaultValue: .init())
        let hub = ReferenceVertex()
        let neighbor = ReferenceVertex()
        for _ in 0 ..< 1_024 { _ = store.addEdge(from: hub, to: neighbor) }

        neighbor.hashCalls = 0
        store.removeIncidentEdges(of: hub, properties: &properties)

        #expect(neighbor.hashCalls == 0)
        #expect(store.edgeCount == 0)
        #expect(store.inDegree(of: neighbor) == 0)
    }

    @Test(arguments: [2, 8, 64, 600], [0, 40, 1_500])
    func removingAVertexMatchesRemovingItsEdgesOneAtATime(incident: Int, others: Int) {
        func check<Store: EdgeStorage>(_ empty: Store, _ vertices: [Store.Vertex]) {
            let hub = vertices[0]
            var store = empty
            var properties = DictionaryPropertyMap<Store.Edge, EdgePropertyValues>(defaultValue: .init())
            // Spread the incident edges over the whole table. The hub has edges in both
            // directions, loops and parallel edges.
            let total = incident + others
            for i in 0 ..< total {
                let (source, destination) =
                    if i * incident / total == (i + 1) * incident / total {
                        (1 + i % 13, 1 + i % 17)
                    } else if i.isMultiple(of: 7) {
                        (0, 0)
                    } else if i.isMultiple(of: 2) {
                        (0, 1 + i % 5)
                    } else {
                        (1 + i % 50, 0)
                    }
                let edge = store.addEdge(from: vertices[source], to: vertices[destination])
                properties[edge].label = "\(i)"
            }
            let original = store
            var expected = store
            var expectedProperties = properties
            for edge in store.edges() {
                guard let (source, destination) = store.endpoints(of: edge), source == hub || destination == hub else { continue }
                expected.remove(edge: edge)
                expectedProperties.removeValue(forKey: edge, defaultValue: .init())
            }

            store.removeIncidentEdges(of: hub, properties: &properties)
            #expect(store.edgeCount == others)
            #expect(store.edges().elementsEqual(expected.edges()))
            for vertex in vertices {
                #expect(store.outgoingEdges(of: vertex).elementsEqual(expected.outgoingEdges(of: vertex)))
                #expect(store.incomingEdges(of: vertex).elementsEqual(expected.incomingEdges(of: vertex)))
            }
            for edge in original.edges() { #expect(properties[edge].label == expectedProperties[edge].label) }
            #expect(original.edgeCount == total)
            #expect(original.outDegree(of: hub) + original.inDegree(of: hub) >= incident)

            // The table keeps accepting edges and removals after a rebuild.
            let added = store.addEdge(from: hub, to: vertices[1])
            #expect(!original.edges().contains(added))
            #expect(store.outgoingEdges(of: hub).elementsEqual([added]))
            store.remove(edge: added)
            #expect(store.edges().elementsEqual(expected.edges()))
        }
        check(OrderedEdgeStorage<Int>(), Array(0 ... 50))
        check(OrderedEdgeStorage<Int>().indexed(), Array(0 ... 50))

        // The default vertex type takes a separate path.
        var storage = OrderedVertexStorage()
        let vertices = (0 ... 50).map { _ in storage.addVertex() }
        check(OrderedEdgeStorage<OrderedVertexStorage.Vertex>(), vertices)
        check(OrderedEdgeStorage<OrderedVertexStorage.Vertex>().indexed(), vertices)
    }

    @Test func matrixRemovalClearsOnlyRetiredPropertiesAndPreservesCopies() throws {
        var graph = AdjacencyMatrix()
        let a = graph.addVertex { $0.label = "a" }
        let b = graph.addVertex { $0.label = "b" }
        let incoming = try #require(graph.addEdge(from: a, to: b) { $0.label = "incoming" })
        let outgoing = try #require(graph.addEdge(from: b, to: a) { $0.label = "outgoing" })
        let loop = try #require(graph.addEdge(from: b, to: b) { $0.label = "loop" })
        let other = try #require(graph.addEdge(from: a, to: a) { $0.label = "other" })
        let original = graph

        graph.remove(vertex: b)
        #expect(graph.edgeCount == 1)
        #expect(graph[a].label == "a")
        #expect(graph[b].label.isEmpty)
        #expect(graph[incoming].label.isEmpty)
        #expect(graph[outgoing].label.isEmpty)
        #expect(graph[loop].label.isEmpty)
        #expect(graph[other].label == "other")
        graph.remove(edge: other)
        #expect(graph[other].label.isEmpty)
        #expect(graph.edgeCount == 0)
        #expect(original.edgeCount == 4)
        #expect(original[b].label == "b")
        #expect(original[loop].label == "loop")
        #expect(original[incoming].label == "incoming")
        #expect(original[outgoing].label == "outgoing")
        #expect(original[other].label == "other")
    }

    @Test func explicitCachedBaseEditsKeepIncidenceConsistent() {
        var storage = OrderedEdgeStorage<Int>().indexed()
        let first = storage.addEdge(from: 1, to: 2)
        let copy = storage
        let second = storage.base.addEdge(from: 1, to: 3)

        #expect(Array(storage.outgoingEdges(of: 1)) == [first, second])
        #expect(Array(storage.incomingEdges(of: 3)) == [second])
        #expect(Array(copy.outgoingEdges(of: 1)) == [first])
        #expect(copy.incomingEdges(of: 3).isEmpty)

        storage.base.remove(edge: first)
        #expect(Array(storage.outgoingEdges(of: 1)) == [second])
        #expect(storage.incomingEdges(of: 2).isEmpty)

        var replacement = OrderedEdgeStorage<Int>()
        let replacementEdge = replacement.addEdge(from: 4, to: 5)
        storage.base = replacement
        #expect(storage.outgoingEdges(of: 1).isEmpty)
        #expect(Array(storage.outgoingEdges(of: 4)) == [replacementEdge])
        #expect(Array(storage.incomingEdges(of: 5)) == [replacementEdge])
    }

    @Test func retiringAVertexPreservesBothDirectionsAtSurvivingVertices() {
        var store = IndexedOrderedEdgeStorage<Int>()
        let first = store.addEdge(from: 1, to: 2)
        let removed = store.addEdge(from: 2, to: 0)
        let loop = store.addEdge(from: 2, to: 2)
        let parallel = store.addEdge(from: 1, to: 2)
        let reverse = store.addEdge(from: 2, to: 1)
        let snapshot = store

        store.remove(edge: removed)
        store.removeIsolatedVertex(0)
        let replacement = store.addEdge(from: 0, to: 2)

        #expect(Array(store.incomingEdges(of: 2)) == [first, loop, parallel, replacement])
        #expect(Array(store.outgoingEdges(of: 2)) == [loop, reverse])
        #expect(Array(store.outgoingEdges(of: 0)) == [replacement])
        #expect(store.incomingEdges(of: 0).isEmpty)
        #expect(Array(snapshot.incomingEdges(of: 0)) == [removed])
        #expect(Array(snapshot.outgoingEdges(of: 2)) == [removed, loop, reverse])
    }

    @Test func cachedMutationPreservesSurvivorOrderDuringChurn() {
        var storage = OrderedEdgeStorage<Int>().indexed()
        let first = storage.addEdge(from: 1, to: 2)
        let second = storage.addEdge(from: 1, to: 3)
        let third = storage.addEdge(from: 1, to: 4)
        storage.remove(edge: second)
        let fourth = storage.addEdge(from: 1, to: 5)

        #expect(Array(storage.edges()) == [first, third, fourth])
        #expect(Array(storage.outgoingEdges(of: 1)) == [first, third, fourth])
        #expect(storage.incomingEdges(of: 3).isEmpty)
        for _ in 0 ..< 100 {
            let temporary = storage.addEdge(from: 1, to: 6)
            storage.remove(edge: temporary)
        }
        #expect(Array(storage.outgoingEdges(of: 1)) == [first, third, fourth])
        #expect(storage.incomingEdges(of: 6).isEmpty)
    }

    @Test func legacyStorageAndPropertyMapConformersKeepWorking() {
        var graph = StorageBackedAdjacencyList(
            vertexStorage: OrderedVertexStorage(),
            edgeStorage: ReplacingLegacyStorage<OrderedVertexStorage.Vertex>().indexed(),
            vertexPropertyStorage: LegacyPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>(defaultValue: .init()),
            edgePropertyStorage: LegacyPropertyMap<Int, EdgePropertyValues>(defaultValue: .init())
        )
        let a = graph.addVertex { $0.label = "a" }
        let b = graph.addVertex()
        let c = graph.addVertex()
        let old = graph.addEdge(from: a, to: b) { $0.label = "old" }!
        let replacement = graph.addEdge(from: a, to: c)!

        #expect(graph[replacement].label.isEmpty)
        #expect(graph[old].label.isEmpty)
        #expect(graph.incomingEdges(of: b).isEmpty)
        #expect(Array(graph.incomingEdges(of: c)) == [replacement])

        graph.remove(vertex: a)
        #expect(graph[a].label.isEmpty)
        #expect(graph.edgeCount == 0)
    }

    @Test func customStorageCanReportIncrementalChangesWithoutScanningEdges() {
        let counter = EdgeReadCounter()
        var storage = IncrementalReplacementStorage<Int>(counter: counter).indexed()
        counter.reads = 0
        for destination in 1 ... 100 {
            let edge = storage.addEdge(from: 0, to: destination)
            #expect(Array(storage.outgoingEdges(of: 0)) == [edge])
            #expect(Array(storage.incomingEdges(of: destination)) == [edge])
            #expect(storage.incomingEdges(of: destination - 1).isEmpty)
        }
        #expect(counter.reads == 0, "an incremental custom adapter must not fall back to whole-storage scans")
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
        @Test func retiringAVertexThroughAPropertyViewPreservesSnapshots() {
            enum Degree: VertexProperty { static let defaultValue = 0 }

            func check<S: EdgeStorage>(_ store: S) where S.Vertex == ReferenceVertex {
                var graph = StorageBackedAdjacencyList(
                    vertexStorage: ReferenceVertexStorage(),
                    edgeStorage: store
                ).withVertexProperty(for: Degree.self) { vertex, base in base.outDegree(of: vertex) }
                let source = graph.addVertex()
                weak var removed: ReferenceVertex?
                weak var property: LifetimeValue?
                do {
                    let stop = graph.addVertex()
                    removed = stop
                    let edge = graph.addEdge(from: source, to: stop)!
                    graph[edge][LifetimeProperty.self] = LifetimeValue()
                    property = graph[edge][LifetimeProperty.self]
                    graph.addEdge(from: stop, to: source)
                    let original = graph
                    graph.remove(vertex: stop)
                    #expect(graph[source][Degree.self] == 0)
                    #expect(original[source][Degree.self] == 1)
                    #expect(original.destination(of: edge) === stop)
                    #expect(original[edge][LifetimeProperty.self] === property)
                    #expect(property != nil)
                }
                #expect(removed == nil)
                #expect(property == nil)
                #expect(graph.edgeCount == 0)
            }

            check(COOEdgeStorage())
            check(COOEdgeStorage().indexed())
            check(CSREdgeStorage())
            check(CSREdgeStorage().indexed())
        }

        @Test func compressedRowsReuseVacanciesAcrossBlockBoundaries() {
            var storage = CSREdgeStorage<Int>()
            let width = CSREdgeStorage<Int>.RowBlock.capacity * 2 + 1
            let edges = (0 ..< width).map { storage.addEdge(from: $0, to: -1) }
            let copy = storage
            for index in stride(from: 0, to: width, by: 2) {
                storage.remove(edge: edges[index])
                storage.removeIsolatedVertex(index)
            }
            for index in stride(from: 0, to: width, by: 2) {
                let vertex = index + width
                let edge = storage.addEdge(from: vertex, to: -2)
                #expect(storage.outgoingEdges(of: vertex) == [edge])
                #expect(storage.outgoingEdges(of: index).isEmpty)
                #expect(copy.outgoingEdges(of: index) == [edges[index]])
            }
            for index in stride(from: 1, to: width, by: 2) {
                #expect(storage.outgoingEdges(of: index) == [edges[index]])
            }
            #expect(storage.blocks.count == copy.blocks.count)
            #expect(storage.vertexIndex.count == width)
            #expect(storage.inDegree(of: -1) == width / 2)
            #expect(storage.inDegree(of: -2) == width / 2 + 1)
        }

        @Test func reusedCOOAndCSRDescriptorsStartWithFreshProperties() {
            func check<Store: EdgeStorage>(_ storage: Store) where Store.Vertex == OrderedVertexStorage.Vertex {
                var graph = StorageBackedAdjacencyList(edgeStorage: storage)
                let a = graph.addVertex()
                let b = graph.addVertex()
                let c = graph.addVertex()
                let old = graph.addEdge(from: a, to: b) { $0.label = "old" }!
                graph.remove(edge: old)
                let replacement = graph.addEdge(from: a, to: c)!

                #expect(replacement == old, "the fixture must exercise descriptor reuse")
                #expect(graph[replacement].label.isEmpty)
                #expect(graph.inDegree(of: b) == 0)
                #expect(graph.inDegree(of: c) == 1)
            }
            check(COOEdgeStorage())
            check(COOEdgeStorage().indexed())
            check(CSREdgeStorage())
            check(CSREdgeStorage().indexed())
        }

        @Test func binaryReplacementRemovesOldIncidenceAndProperties() {
            func check<Store: EdgeStorage>(_ storage: Store) where Store.Vertex == OrderedVertexStorage.Vertex {
                var graph = StorageBackedAdjacencyList(edgeStorage: storage)
                let parent = graph.addVertex()
                let left = graph.addVertex()
                let right = graph.addVertex()
                let replacement = graph.addVertex()
                let leftEdge = graph.addEdge(from: parent, to: left)!
                let oldRight = graph.addEdge(from: parent, to: right) { $0.label = "old" }!
                let copy = graph
                let newRight = graph.addEdge(from: parent, to: replacement)!

                #expect(graph.edgeCount == 2)
                #expect(Array(graph.outgoingEdges(of: parent)) == [leftEdge, newRight])
                #expect(graph.inDegree(of: right) == 0)
                #expect(graph.inDegree(of: replacement) == 1)
                #expect(graph[oldRight].label.isEmpty)
                #expect(copy.inDegree(of: right) == 1)
                #expect(copy[oldRight].label == "old")

                graph.remove(vertex: parent)
                #expect(graph.edgeCount == 0)
                #expect(graph.inDegree(of: left) == 0)
                #expect(graph.inDegree(of: replacement) == 0)
            }
            check(BinaryEdgeStore())
            check(BinaryEdgeStore().indexed())
        }

        @Test func descriptorReuseRestoresConfiguredPropertyMapDefaults() {
            var defaults = EdgePropertyValues()
            defaults.label = "default"
            var graph = StorageBackedAdjacencyList(
                vertexStorage: OrderedVertexStorage(),
                edgeStorage: COOEdgeStorage<OrderedVertexStorage.Vertex>(),
                vertexPropertyStorage: DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>(defaultValue: .init()),
                edgePropertyStorage: DictionaryPropertyMap<COOEdgeStorage<OrderedVertexStorage.Vertex>.Edge, EdgePropertyValues>(defaultValue: defaults)
            )
            let a = graph.addVertex()
            let b = graph.addVertex()
            let edge = graph.addEdge(from: a, to: b) { $0.label = "custom" }!
            graph.remove(edge: edge)
            let replacement = graph.addEdge(from: b, to: a)!

            #expect(graph[replacement].label == "default")
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
        @Test func movingABipartiteHubPreservesOtherPairs() {
            var graph = BipartiteAdjacencyList()
            let hub = graph.addVertex(to: .left)
            let left = graph.addVertex(to: .left)
            let right = graph.addVertex(to: .right)
            let kept = graph.addEdge(from: left, to: right) { $0.label = "kept" }!
            let removed = graph.addEdge(from: right, to: hub) { $0.label = "removed" }!
            for _ in 0 ..< 512 { graph.addEdge(from: hub, to: right) }

            graph.move(vertex: hub, to: .right)

            #expect(graph.partition(of: hub) == .right)
            #expect(Array(graph.edges()) == [kept])
            #expect(graph[removed].label.isEmpty)
            #expect(graph[kept].label == "kept")
            #expect(graph.addEdge(from: left, to: hub) != nil)
        }

        @Test func bipartiteVertexRemovalClearsTopologyAndPropertyLifetimes() {
            var graph = BipartiteAdjacencyList()
            let left = graph.addVertex(to: .left)
            graph[left].label = "left"
            let right = graph.addVertex(to: .right)
            let edge = graph.addEdge(from: left, to: right) { $0.label = "edge" }!
            let original = graph

            graph.remove(vertex: left)

            #expect(graph.edgeCount == 0)
            #expect(graph.inDegree(of: right) == 0)
            #expect(graph.partition(of: left) == nil)
            #expect(graph[left].label.isEmpty)
            #expect(graph[edge].label.isEmpty)
            #expect(original[left].label == "left")
            #expect(original[edge].label == "edge")
        }
    #endif
}

private final class LifetimeValue: Sendable {}

private enum LifetimeProperty: VertexProperty, EdgeProperty {
    static let defaultValue: LifetimeValue? = nil
}

private final class ReferenceVertex: Hashable {
    static func == (lhs: ReferenceVertex, rhs: ReferenceVertex) -> Bool { lhs === rhs }
    var hashCalls = 0
    func hash(into hasher: inout Hasher) {
        hashCalls += 1
        hasher.combine(ObjectIdentifier(self))
    }
}

private struct ReferenceVertexStorage: VertexStorage {
    var stored: Set<ReferenceVertex> = []
    var vertexCount: Int { stored.count }

    mutating func addVertex() -> ReferenceVertex {
        let vertex = ReferenceVertex()
        stored.insert(vertex)
        return vertex
    }

    mutating func remove(vertex: ReferenceVertex) { stored.remove(vertex) }
    func contains(_ vertex: ReferenceVertex) -> Bool { stored.contains(vertex) }
    func vertices() -> Set<ReferenceVertex> { stored }
}

private struct LegacyPropertyMap<Key: Hashable, Value>: MutablePropertyMap {
    var values: [Key: Value] = [:]
    let defaultValue: Value

    subscript(key: Key) -> Value {
        get { values[key] ?? defaultValue }
        set { values[key] = newValue }
    }
}

private struct ReplacingLegacyStorage<Vertex: Hashable>: EdgeStorage {
    var endpoints: (source: Vertex, destination: Vertex)?

    var edgeCount: Int { endpoints == nil ? 0 : 1 }

    mutating func addEdge(from source: Vertex, to destination: Vertex) -> Int {
        endpoints = (source, destination)
        return 0
    }

    mutating func remove(edge: Int) {
        if edge == 0 { endpoints = nil }
    }

    func endpoints(of edge: Int) -> (source: Vertex, destination: Vertex)? { edge == 0 ? endpoints : nil }
    func edges() -> UniqueElements<Int> { endpoints == nil ? [] : [0] }
    func outgoingEdges(of vertex: Vertex) -> UniqueElements<Int> { endpoints?.source == vertex ? [0] : [] }
    func incomingEdges(of vertex: Vertex) -> UniqueElements<Int> { endpoints?.destination == vertex ? [0] : [] }
    func outDegree(of vertex: Vertex) -> Int { outgoingEdges(of: vertex).count }
    func inDegree(of vertex: Vertex) -> Int { incomingEdges(of: vertex).count }
}

private final class EdgeReadCounter {
    var reads = 0
}

private struct IncrementalReplacementStorage<Vertex: Hashable>: EdgeStorage {
    var base = ReplacingLegacyStorage<Vertex>()
    let counter: EdgeReadCounter

    var edgeCount: Int { base.edgeCount }

    mutating func addEdge(from source: Vertex, to destination: Vertex) -> Int {
        base.addEdge(from: source, to: destination)
    }

    mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Int> {
        let removed = base.endpoints.map { [(edge: 0, source: $0.source, destination: $0.destination)] } ?? []
        return EdgeInsertion(edge: addEdge(from: source, to: destination), removedEdges: removed)
    }

    mutating func remove(edge: Int) { base.remove(edge: edge) }
    func endpoints(of edge: Int) -> (source: Vertex, destination: Vertex)? { base.endpoints(of: edge) }
    func edges() -> UniqueElements<Int> {
        counter.reads += 1
        return base.edges()
    }
    func outgoingEdges(of vertex: Vertex) -> UniqueElements<Int> { base.outgoingEdges(of: vertex) }
    func incomingEdges(of vertex: Vertex) -> UniqueElements<Int> { base.incomingEdges(of: vertex) }
    func outDegree(of vertex: Vertex) -> Int { base.outDegree(of: vertex) }
    func inDegree(of vertex: Vertex) -> Int { base.inDegree(of: vertex) }
}
