#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct WeakLabelInputTests {
        // The fork 1 -> 0, 1 -> 2 needs both directions. Vertex 3 is isolated.
        private final class Input: BidirectionalGraph, VertexListGraph {
            let links = [(1, 0), (1, 2), (1, 2), (0, 0)]
            var vertexCount: Int { 4 }
            var listings = 0
            var forward: [Int] = []
            var backward: [Int] = []
            var sources: [Int] = []
            var destinations: [Int] = []

            func vertices() -> AnyIterator<Int> {
                listings += 1
                let order = listings == 1 ? [3, 0, 2, 1] : []
                return AnyIterator(order.makeIterator())
            }

            func outgoingEdges(of v: Int) -> [Int] {
                guard !forward.contains(v) else {
                    Issue.record("Reopened outgoing row at \(v)")
                    return []
                }
                forward.append(v)
                return links.indices.filter { links[$0].0 == v }
            }

            func incomingEdges(of v: Int) -> [Int] {
                guard !backward.contains(v) else {
                    Issue.record("Reopened incoming row at \(v)")
                    return []
                }
                backward.append(v)
                return links.indices.filter { links[$0].1 == v }
            }

            func source(of edge: Int) -> Int? {
                sources.append(edge)
                return links[edge].0
            }

            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return links[edge].1
            }
        }

        private func checkRoads<G: BidirectionalGraph & VertexListGraph>(
            _ graph: G,
            input: Input,
            index: @escaping (G.VertexDescriptor) -> Int
        ) {
            var labels = IndexedPropertyMap(count: 5, repeating: Int?.some(42), index: index)
            let count = graph.components.weak(storingLabelsIn: &labels)
            #expect(count == 2)
            #expect(labels.values == [1, 1, 1, 0, 42])
            #expect(input.listings == 1)
            #expect(input.forward.sorted() == [0, 1, 2, 3])
            #expect(input.backward.sorted() == [0, 1, 2, 3])
        }

        @Test func labelingReusesTheEndpointsCheckedByAVertexFilter() {
            let input = Input()
            checkRoads(input.filterVertices { _ in true }, input: input, index: { $0 })
            #expect(input.sources.sorted() == Array(input.links.indices))
            #expect(input.destinations.sorted() == Array(input.links.indices))
        }

        @Test func undirectedRowsSupplyBothDirectionsOnce() {
            let input = Input()
            checkRoads(input.undirected(), input: input, index: { $0 })
        }

        @Test(arguments: [false, true])
        func filteredRoadsKeepIncomingNeighbors(oneWay: Bool) {
            let input = Input()
            let roads = input.undirected().filterEdges { !oneWay || !$0.flipped }
            checkRoads(roads, input: input, index: { $0 })
        }

        private struct Stop { let id: Int }
        private struct Stops: BidirectionalGraph, VertexListGraph {
            let input = Input()
            var vertexCount: Int { input.vertexCount }
            func vertices() -> [Stop] { input.vertices().map(Stop.init) }
            func outgoingEdges(of v: Stop) -> [Int] { input.outgoingEdges(of: v.id) }
            func incomingEdges(of v: Stop) -> [Int] { input.incomingEdges(of: v.id) }
            func source(of edge: Int) -> Stop? { input.source(of: edge).map(Stop.init) }
            func destination(of edge: Int) -> Stop? { input.destination(of: edge).map(Stop.init) }
        }

        @Test func reversedOneWayRoadsWithoutHashing() {
            let stops = Stops()
            let roads = stops.undirected().filterEdges { $0.flipped }.reversed()
            checkRoads(roads, input: stops.input, index: \Stop.id)
        }

        private enum Toll: EdgeProperty { static let defaultValue = 0 }
        private enum Zone: VertexProperty { static let defaultValue = 0 }

        @Test func computedPropertiesPreserveOneWayRoadsWithoutHashing() {
            let stops = Stops()
            let roads = stops.undirected().filterEdges { !$0.flipped }
            let priced = roads.withEdgeProperty(for: Toll.self) { _, _ in
                Issue.record("Labeling does not need tolls")
                return 0
            }
            let zoned = priced.reversed().withVertexProperty(for: Zone.self) { _, _ in
                Issue.record("Labeling does not need zones")
                return 0
            }
            checkRoads(zoned, input: stops.input, index: \Stop.id)
        }

        @Test func orderingBeforeOrAfterAOneWayFilterKeepsTheSameNeighbors() {
            let first = Stops()
            let sorted = first.undirected().orderingOutgoingEdges { $0.base < $1.base }
            checkRoads(sorted.filterEdges { !$0.flipped }, input: first.input, index: \Stop.id)

            let second = Stops()
            let directed = second.undirected().filterEdges { !$0.flipped }
            let roads = directed.orderingOutgoingEdges { a, b in
                #expect(!a.flipped && !b.flipped)
                return a.base < b.base
            }
            checkRoads(roads, input: second.input, index: \Stop.id)
        }

        @Test(arguments: [false, true])
        func separateFiltersMustKeepTheSameIncidence(keepForward: Bool) {
            let stops = Stops()
            let roads = stops.undirected().filterEdges { !$0.flipped }
                .withEdgeProperty(for: Toll.self) { _, _ in 1 }
                .filterEdges { edge in
                    #expect(!edge.flipped)
                    return keepForward
                }
            var labels = IndexedPropertyMap(count: 4, repeating: Int?.none, index: \Stop.id)
            let count = roads.components.weak(storingLabelsIn: &labels)
            #expect(count == (keepForward ? 2 : 4))
            #expect(labels.values == (keepForward ? [1, 1, 1, 0] : [1, 3, 2, 0]))
            #expect(stops.input.forward.sorted() == [0, 1, 2, 3])
            #expect(stops.input.backward.sorted() == [0, 1, 2, 3])
        }

        @Test func cancellingTheFilterSkipsTheOppositeIncidence() async {
            await Task {
                let input = Input()
                var calls = 0
                let roads = input.undirected().filterEdges { _ in
                    calls += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                    return false
                }
                var labels = IndexedPropertyMap(count: 4, repeating: Int?.none)
                let count = try? roads.withTaskCancellation { graph in
                    graph.components.weak(storingLabelsIn: &labels)
                }
                #expect(count == nil)
                #expect(calls == 1)
            }.value
        }

        private struct Labels: MutablePropertyMap {
            var values: [Int: Int] = [:]
            let step: () -> Void
            subscript(key: Int) -> Int? {
                get {
                    step()
                    return values[key]
                }
                set {
                    step()
                    values[key] = newValue
                }
            }
        }

        @Test func cancellingOnASuccessorLeavesTheIncomingRowUnopened() async {
            await Task {
                let input = Input()
                var labels = Labels {
                    // The loop at 0 is the first outgoing neighbor in listing order.
                    if input.forward.last == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let count = try? input.withTaskCancellation { graph in
                    graph.components.weak(storingLabelsIn: &labels)
                }
                #expect(count == nil)
                #expect(input.forward == [3, 0])
                #expect(input.backward == [3])
            }.value
        }

        @Test func cancellingDuringALabelReadDoesNotWriteAnotherLabel() async {
            await Task {
                let input = Input()
                var steps = 0
                var labels = Labels {
                    steps += 1
                    // Four clears followed by the first root lookup.
                    if steps == 5 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let count = try? input.withTaskCancellation { graph in
                    graph.components.weak(storingLabelsIn: &labels)
                }
                #expect(count == nil)
                #expect(steps == 5)
                #expect(input.forward.isEmpty && input.backward.isEmpty)
            }.value
        }

        private func labelOutgoing<G: IncidenceGraph & VertexListGraph>(_ graph: G, into map: inout some MutablePropertyMap<Int, Int?>) -> Int
        where G.VertexDescriptor == Int {
            graph.components.weak(storingLabelsIn: &map)
        }

        // A helper can choose the query before it knows the graph has a vertex list.
        private func select<G: IncidenceGraph>(_ graph: G) -> ComponentQueries<G> where G.VertexDescriptor: Hashable {
            graph.components
        }

        // A consumer of the query needs neither incoming rows nor hashable vertices.
        private func assign<G: IncidenceGraph & VertexListGraph>(
            _ query: ComponentQueries<G>,
            into labels: inout some MutablePropertyMap<G.VertexDescriptor, Int?>
        ) -> Int {
            query.weak(storingLabelsIn: &labels)
        }

        @Test func savedQueryKeepsTheAvailableRows() {
            let input = Input()
            let outgoing = select(input)
            #expect(input.listings == 0 && input.forward.isEmpty && input.backward.isEmpty)
            var labels = IndexedPropertyMap(count: 4, repeating: Int?.none)
            #expect(assign(outgoing, into: &labels) == 2)
            #expect(labels.values == [1, 1, 1, 0])
            #expect(input.listings == 1 && input.backward.isEmpty)

            let stops = Stops()
            let both = stops.components
            #expect(stops.input.listings == 0 && stops.input.forward.isEmpty && stops.input.backward.isEmpty)
            var zones = IndexedPropertyMap(count: 4, repeating: Int?.none, index: \Stop.id)
            #expect(assign(both, into: &zones) == 2)
            #expect(zones.values == labels.values)
            #expect(stops.input.listings == 1 && stops.input.backward.sorted() == [0, 1, 2, 3])
        }

        @Test func outgoingOnlyLabelsWriteOneFinalValuePerVertex() {
            let input = Input()
            var steps = 0
            var labels = Labels { steps += 1 }
            let count = labelOutgoing(input, into: &labels)
            #expect(count == 2)
            #expect(steps == input.vertexCount)
            #expect(labels.values == [3: 0, 0: 1, 1: 1, 2: 1])
        }

        @Test(arguments: [false, true])
        func bothStrategiesLabelInListingOrder(bidirectional: Bool) {
            let graph = Input()
            var labels = IndexedPropertyMap(count: 5, repeating: Int?.some(42))
            let count =
                bidirectional
                ? graph.components.weak(storingLabelsIn: &labels)
                : labelOutgoing(graph, into: &labels)
            #expect(count == 2)
            #expect((0 ..< 5).map { labels[$0] } == [1, 1, 1, 0, 42])
            #expect(graph.listings == 1)
            #expect(graph.forward.sorted() == [0, 1, 2, 3])
            #expect(graph.backward.count == (bidirectional ? 4 : 0))
        }
    }
#endif
