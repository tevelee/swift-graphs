#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct PrimListingTests {
        private final class Input: UndirectedIncidenceGraph, VertexListGraph {
            // Two components with edges, then a singleton. The vertex cursor is shared with the count.
            private var next = 0
            private(set) var openings = 0
            private(set) var rows: [Int] = []
            private(set) var reads: [Int] = []
            var vertexCount: Int { Array(vertices()).count }

            func vertices() -> AnyIterator<Int> {
                openings += 1
                return AnyIterator {
                    guard self.next < 5 else { return nil }
                    self.reads.append(self.next)
                    defer { self.next += 1 }
                    return self.next
                }
            }

            func outgoingEdges(of v: Int) -> [Int] {
                rows.append(v)
                return v < 4 ? [v] : []
            }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { edge ^ 1 }
            func edgeIdentity(of edge: Int) -> Int { edge / 2 }
        }

        private struct Parallel: UndirectedIncidenceGraph, VertexListGraph {
            var vertexCount: Int { 2 }
            func vertices() -> AnyIterator<Int> { AnyIterator((0 ..< 2).makeIterator()) }
            func outgoingEdges(of vertex: Int) -> Range<Int> { vertex == 0 ? 0 ..< 100 : 100 ..< 200 }
            func source(of edge: Int) -> Int? { edge < 100 ? 0 : 1 }
            func destination(of edge: Int) -> Int? { edge < 100 ? 1 : 0 }
            func edgeIdentity(of edge: Int) -> Int { edge % 100 }
        }

        @Test func exhaustedFrontierDoesNotDrainTheHeap() {
            var skipped = 0
            let forest = Parallel().minimumSpanningForest(
                using: .prim(weight: .uniform(1)).observing { if case .edgeSkipped = $0 { skipped += 1 } }
            )
            #expect(forest.edgeCount == 1)
            #expect(skipped == 0)
        }

        @Test func forestRetainsLaterComponentsAndIsolates() {
            let graph = Input()
            let forest = graph.minimumSpanningForest(using: .prim(weight: .uniform(3)))
            #expect(graph.openings == 1)
            #expect(graph.rows == [0, 1, 2, 3, 4])
            #expect(Array(forest.vertices()) == [0, 1, 2, 3, 4])
            #expect(forest.edges() == [0, 2])
            #expect(forest.totalWeight == 6)
        }

        @Test func firstEdgeConsumesOneRootAndOneRow() {
            let graph = Input()
            let edges = graph.spanningTreeEdges(using: .prim(weight: .uniform(1)))
            #expect(graph.openings == 0)
            let iterator = edges.makeIterator()
            #expect(iterator.next() == 0)
            #expect(graph.reads == [0])
            #expect(graph.rows == [0])
            #expect(iterator.next() == 2)
            #expect(graph.reads == [0, 1, 2])
            #expect(iterator.next() == nil)
            #expect(graph.openings == 1)
            #expect(graph.rows == [0, 1, 2, 3, 4])
        }

        @Test func rootedSelectionStopsLookingForRootsAtTheStartVertex() {
            let graph = Input()
            let tree = graph.minimumSpanningTree(using: .prim(weight: .uniform(3)).startingAt(2))
            #expect(tree?.edges() == [2])
            #expect(graph.openings == 1)
            #expect(graph.reads == [0, 1, 2])
            #expect(graph.rows == [2, 3])
        }

        @Test func isolatedAndAbsentRootsStayDistinct() {
            let graph = Input()
            let tree = graph.minimumSpanningTree(using: .prim(weight: .uniform(1)).startingAt(4))
            #expect(tree?.vertexCount == 1)
            #expect(graph.rows == [4])
            let other = Input()
            #expect(other.minimumSpanningTree(using: .prim(weight: .uniform(1)).startingAt(5)) == nil)
            #expect(other.openings == 1)
            #expect(other.rows.isEmpty)
        }
    }
#endif
