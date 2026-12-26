#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Testing

    @testable import Graphs

    struct ComplementOperationCountTests {
        private final class Stream: EdgeLookupGraph, VertexListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            let vertexCount: Int
            var listings = 0
            var pulls = 0
            var lookups = 0
            var cancelAt: Int?
            var cancelAtEnd = false

            init(_ size: Int) { vertexCount = size }

            func vertices() -> AnyIterator<Int> {
                listings += 1
                return AnyIterator {
                    guard self.pulls < self.vertexCount else {
                        if self.cancelAtEnd { withUnsafeCurrentTask { $0?.cancel() } }
                        return nil
                    }
                    defer { self.pulls += 1 }
                    return self.pulls
                }
            }

            func edge(from source: Int, to destination: Int) -> SimpleEdge<Int>? {
                lookups += 1
                if lookups == cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                return source + 1 == destination ? .init(source: source, destination: destination) : nil
            }
        }

        @Test(arguments: [0, 1, 2, 4, 17])
        func listsOnceAndChecksEachOrderedPairOnce(size: Int) {
            let graph = Stream(size)
            let expected = (0 ..< size).flatMap { source in
                (0 ..< size).compactMap { destination -> SimpleEdge<Int>? in
                    guard source != destination, source + 1 != destination else { return nil }
                    return .init(source: source, destination: destination)
                }
            }
            let edges = graph.complement().edges().map { SimpleEdge(source: $0.source, destination: $0.destination) }
            #expect(edges == expected)
            #expect(graph.listings == 1)
            #expect(graph.pulls == size)
            #expect(graph.lookups == size * (size - 1))
            #expect(Stream(size).complement().edgeCount == expected.count)
        }

        @Test func pointLookupReadsOnlyThroughBothEndpoints() {
            let forward = Stream(1000)
            #expect(forward.complement().edge(from: 2, to: 8) == .init(source: 2, destination: 8))
            #expect(forward.listings == 1 && forward.pulls == 9 && forward.lookups == 1)

            let backward = Stream(1000)
            #expect(backward.complement().edge(from: 8, to: 2) == .init(source: 8, destination: 2))
            #expect(backward.listings == 1 && backward.pulls == 9 && backward.lookups == 1)

            let present = Stream(1000)
            #expect(present.complement().edge(from: 7, to: 8) == nil)
            #expect(present.listings == 1 && present.pulls == 9 && present.lookups == 1)
        }

        @Test func pointLookupRequiresDistinctListedEndpoints() {
            for (source, destination) in [(0, 0), (0, 4), (4, 0)] {
                let graph = Stream(4)
                #expect(graph.complement().edge(from: source, to: destination) == nil)
                #expect(graph.lookups == 0)
            }
        }

        @Test func cancelledPointLookupDoesNotReturnAMissingEdge() async {
            await Task {
                let graph = Stream(6)
                graph.cancelAt = 1
                let result = try? graph.withTaskCancellation { view in
                    #expect(view.complement().edge(from: 1, to: 4) == nil)
                    return true
                }
                #expect(result == nil && graph.lookups == 1)
            }.value
        }

        @Test func firstMissingEdgeReadsOnlyTheRequiredPrefix() {
            let graph = Stream(1000)
            var edges = graph.complement().edges().makeIterator()
            #expect(graph.pulls == 0)
            #expect(edges.next() == .init(source: 0, destination: 2))
            #expect(graph.listings == 1)
            #expect(graph.pulls == 3)
            #expect(graph.lookups == 2)
        }

        @Test func aRowReadsTheListingOnceInOrder() {
            let graph = Stream(6)
            var row = graph.complement().outgoingEdges(of: 3).makeIterator()
            #expect(row.next()?.destination == 0)
            #expect(graph.pulls == 4, "Only the vertices up to the source are needed to find it")
            #expect(Array(IteratorSequence(row)).map(\.destination) == [1, 2, 5])
            #expect(graph.listings == 1)
            #expect(graph.pulls == 6)
            #expect(graph.lookups == 5)
        }

        @Test func aRowOutsideTheListingIsEmptyWithoutAnyLookup() {
            let graph = Stream(6)
            #expect(Array(graph.complement().outgoingEdges(of: 9)).isEmpty)
            #expect(graph.listings == 1)
            #expect(graph.lookups == 0)
        }

        @Test func aRowInterruptedBeforeItsSourceStaysFinished() async {
            await Task {
                let graph = Stream(6)
                graph.cancelAt = 2
                let result = try? graph.withTaskCancellation { view in
                    var row = view.complement().outgoingEdges(of: 3).makeIterator()
                    #expect(row.next()?.destination == 0)
                    #expect(row.next() == nil)
                    #expect(row.next() == nil)
                    return graph.lookups
                }
                #expect(result == nil)
                #expect(graph.lookups == 2)
            }.value
        }

        @Test func cancellationDuringLookupDoesNotPublishThePair() async {
            await Task {
                let graph = Stream(8)
                graph.cancelAt = 2
                let result = try? graph.withTaskCancellation { view in
                    var edges = view.complement().edges().makeIterator()
                    #expect(edges.next() == nil)
                    return graph.lookups
                }
                #expect(result == nil)
                #expect(graph.lookups == 2)
                #expect(Stream(4).complement().edgeCount == 9)
            }.value
        }

        @Test func cancellationAtEndOfListingStopsBeforeReplayingVertices() async {
            await Task {
                let graph = Stream(3)
                graph.cancelAtEnd = true
                let result = try? graph.withTaskCancellation { view in
                    Array(view.complement().edges()).count
                }
                #expect(result == nil)
                #expect(graph.lookups == 2)
            }.value
        }

        @Test func cancellationStopsReplay() async {
            await Task {
                let graph = Stream(4)
                let result = try? graph.withTaskCancellation { view in
                    var edges = view.complement().edges().makeIterator()
                    #expect(edges.next() == .init(source: 0, destination: 2))
                    #expect(edges.next() == .init(source: 0, destination: 3))
                    #expect(edges.next() == .init(source: 1, destination: 0))
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(edges.next() == nil)
                    return graph.lookups
                }
                #expect(result == nil)
                #expect(graph.lookups == 4)
            }.value
        }
    }

    extension ComplementOperationCountTests {
        private final class Listed: EdgeLookupGraph, VertexListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            var listings = 0
            var lookups = 0

            func vertices() -> [Int] {
                listings += 1
                return [3, 1, 4]
            }

            func edge(from source: Int, to destination: Int) -> SimpleEdge<Int>? {
                lookups += 1
                return nil
            }
        }

        private final class Repeated<Listing: Sequence>: EdgeLookupGraph, VertexListGraph where Listing.Element == Int {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = SimpleEdge<Int>

            let listing: Listing
            var lookups = 0
            var vertexCount: Int { 3 }

            init(_ listing: Listing) { self.listing = listing }
            func vertices() -> Listing { listing }
            func edge(from source: Int, to destination: Int) -> EdgeDescriptor? {
                lookups += 1
                return source == 2 && destination == 1 ? .init(source: source, destination: destination) : nil
            }
        }

        @Test func eachMissingPairAppearsOnceEvenWhenTheListingRepeats() {
            func check<S: Sequence<Int>>(_ listing: () -> S) {
                let input = Repeated(listing())
                let edges = Array(input.complement().edges())
                #expect(edges.map(\.source) == [2, 0, 0, 1, 1])
                #expect(edges.map(\.destination) == [0, 2, 1, 2, 0])
                #expect(input.lookups == 6)
                #expect(Repeated(listing()).complement().edgeCount == 5)

                let row = Repeated(listing())
                #expect(row.complement().outgoingEdges(of: 0).map(\.destination) == [2, 1])
                #expect(row.lookups == 2)
                #expect(Repeated(listing()).complement().outDegree(of: 0) == 2)
                #expect(Repeated(listing()).complement().edges(from: 0, to: 2).count == 1)
            }
            let listing = [2, 2, 0, 1, 0, 2, 1]
            check { listing }
            check { AnyIterator(listing.makeIterator()) }
        }

        @Test func descriptionReadsOneListingForAllRows() {
            let input = Stream(3)
            #expect(input.complement().description == "0 → 2\n1 → 0\n2 → 0, 1")
            #expect(input.listings == 1 && input.pulls == 3 && input.lookups == 6)

            let repeated = Repeated(AnyIterator([2, 1, 2, 0, 1].makeIterator()))
            #expect(repeated.complement().description == "2 → 0\n1 → 2, 0\n0 → 2, 1")
            #expect(repeated.lookups == 6)
            #expect(Stream(2).complement().description == "0\n1 → 0")
            #expect(Stream(0).complement().description == "(empty)")
        }

        @Test func aRepeatedPrefixDoesNotForceTheRestOfTheListing() {
            var pulled: [Int] = []
            let listing = [2, 2, 0, 1, 1].lazy.map { vertex in
                pulled.append(vertex)
                return vertex
            }
            let input = Repeated(listing)
            var cursor = input.complement().edges().makeIterator()
            #expect(pulled.isEmpty)
            #expect(cursor.next() == .init(source: 2, destination: 0))
            #expect(pulled == [2, 2, 0])
            #expect(input.lookups == 1)
        }

        @Test func pointLookupReusesOneCollection() {
            let graph = Listed()
            #expect(graph.complement().edge(from: 3, to: 4) == .init(source: 3, destination: 4))
            #expect(graph.listings == 1 && graph.lookups == 1)
            #expect(graph.complement().edge(from: 3, to: 2) == nil)
            #expect(graph.lookups == 1)
        }

        @Test func reusesACollectionForEverySource() {
            let graph = Listed()
            let edges = Array(graph.complement().edges())
            #expect(edges.map(\.source) == [3, 3, 1, 1, 4, 4])
            #expect(edges.map(\.destination) == [1, 4, 3, 4, 3, 1])
            #expect(graph.listings == 1)
        }

        @Test func aRowReusesOneCollection() {
            let graph = Listed()
            #expect(graph.complement().outgoingEdges(of: 1).map(\.destination) == [3, 4])
            #expect(graph.listings == 1)
            #expect(Array(graph.complement().outgoingEdges(of: 2)).isEmpty)
            #expect(graph.listings == 2)
        }

        @Test func explicitIteratorResumesTheSuppliedRow() {
            let graph = Listed()
            let iterator = ComplementGraphView<Listed>.Edges.Iterator(
                base: graph,
                outer: [4].makeIterator(),
                inner: [3].makeIterator(),
                currentSource: 1
            )
            let edges = Array(IteratorSequence(iterator))
            #expect(edges.map(\.source) == [1, 4, 4])
            #expect(edges.map(\.destination) == [3, 3, 1])
        }
    }

    extension ComplementOperationCountTests {
        @Test func cancellationDoesNotTurnHiddenEdgesIntoMissingPairs() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
                let result = try? graph.withTaskCancellation { view in
                    let complement = view.induced(by: [0, 1, 2]).complement()
                    var edges = complement.edges().makeIterator()
                    var row = complement.outgoingEdges(of: 0).makeIterator()
                    #expect(edges.next() == .init(source: 0, destination: 2))
                    withUnsafeCurrentTask { $0?.cancel() }
                    #expect(edges.next() == nil)
                    #expect(row.next() == nil)
                    #expect(complement.outDegree(of: 0) == 0)
                    return complement.edgeCount
                }
                #expect(result == nil)
            }.value
        }
    }
#endif
