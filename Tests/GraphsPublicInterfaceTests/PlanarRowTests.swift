#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct PlanarRowTests {
        private final class Lines: IncidenceGraph, VertexListGraph {
            struct Service {
                let from: Int
                let to: Int
            }

            let stops: [[Int]]
            var listings = 0
            var rows: [Int] = []
            var links = 0
            var cancelAt: Int?

            init(_ stops: [[Int]]) {
                self.stops = stops
            }

            func vertices() -> [Int] {
                listings += 1
                return Array(stops.indices) + [0]
            }

            func outgoingEdges(of v: Int) -> AnyIterator<Service> {
                rows.append(v)
                var iterator = stops[v].makeIterator()
                return AnyIterator {
                    guard let end = iterator.next() else { return nil }
                    self.links += 1
                    if self.links == self.cancelAt { withUnsafeCurrentTask { $0?.cancel() } }
                    return Service(from: v, to: end)
                }
            }

            func outDegree(of v: Int) -> Int { stops[v].count }
            func source(of edge: Service) -> Int? { edge.from }
            func destination(of edge: Service) -> Int? { edge.to }
        }

        @Test func theBoundCountsDistinctPairsAndIncludesIsolatedStops() {
            let stops = [[0, 1, 1, 2, 3, 4], [0, 2, 3, 4], [3, 4], [4, 0], [1]]
            let dense = Lines(stops)
            #expect(!dense.satisfiesPlanarEdgeBound())
            #expect(dense.listings == 1 && dense.rows == [0, 1, 2, 3] && dense.links == 13)

            // Ten distinct pairs exceed the limit of nine on five vertices, but fit on six.
            let isolated = Lines(stops + [[]])
            #expect(isolated.satisfiesPlanarEdgeBound())
            #expect(isolated.listings == 1 && isolated.rows == Array(0 ... 5) && isolated.links == 15)

            let small = Lines([[1], [2], [3], [0]])
            #expect(small.satisfiesPlanarEdgeBound())
            #expect(small.listings == 1 && small.rows.isEmpty)
        }

        @Test func highVertexPositionsKeepDistinctPairsOn32BitPlatforms() {
            // The last six vertices form K₃,₃. An index of the form u * count + v exceeds Int32.max.
            let count = 50_000
            let left = (count - 6) ..< (count - 3)
            let right = (count - 3) ..< count
            let edges = left.flatMap { u in right.map { v in (u, v) } }
            let listed = InlineGraph(vertices: 0 ..< count, edges: edges)
            #expect(!listed.isPlanar())

            let rows = LazyIncidenceGraph { (v: Int) in
                v == count - 2 ? [count - 1] : []
            }.withVertices(0 ..< count)
            #expect(rows.satisfiesPlanarEdgeBound())
        }

        @Test func aPassingBoundDoesNotDecidePlanarity() {
            let services = [[3, 4, 5], [3, 4, 5], [3, 4, 5], [], [], []]
            #expect(Lines(services).satisfiesPlanarEdgeBound())
            #expect(!Lines(services).planarEmbedding().isPlanar)
        }

        @Test func interruptionStopsInsideTheCurrentRow() async {
            await Task {
                let input = Lines([[1, 2, 3], [4], [], [], []])
                input.cancelAt = 2
                let fits = try? input.withTaskCancellation { graph in
                    let result = graph.satisfiesPlanarEdgeBound()
                    #expect(!result)
                    return result
                }
                #expect(fits == nil)
                #expect(input.rows == [0] && input.links == 2)
            }.value
        }

        @Test func aRingAndAnIsolateNeedOnePassOverTheRows() throws {
            let stops = [[0, 1, 1, 3], [0, 2], [3], [], []]
            let input = Lines(stops)
            let ring = try #require(input.planarEmbedding().embedding)
            #expect(ring.isValid && ring.vertexCount == 5 && ring.edgeCount == 4)
            #expect(Set(ring.neighbors(of: 0)) == [1, 3])
            #expect(ring.rotationSystem[4]?.isEmpty == true)
            #expect(ring.straightLineDrawing()?.positions.count == 5)
            #expect(input.listings == 1 && input.rows == Array(stops.indices))

            let second = Lines(stops)
            var observed: PlanarEmbedding<Int>?
            typealias Embedding = LeftRightPlanarEmbedding<Lines>
            let strategy = Embedding().observing(Embedding.EventCases.planarFound) { observed = $0 }
            let drawing = second.planarDrawing(using: .chrobakPayne().embedding(using: strategy))
            #expect(observed?.rotationSystem == ring.rotationSystem)
            #expect(drawing?.positions.count == 5)
            #expect(second.listings == 1 && second.rows == Array(stops.indices))
        }

        @Test func tenDistinctLinksProveNonplanarityBeforeTheLastRow() throws {
            let stops = [[0, 1, 1, 2, 3, 4], [0, 2, 3, 4], [3, 4], [4, 0], [1]]
            let input = Lines(stops)
            let proof = try #require(input.planarEmbedding().kuratowskiSubgraph)
            #expect(proof.kind == .k5 && proof.edgeCount == 10)
            #expect(input.rows == [0, 1, 2, 3] && input.links == 13)
            let second = Lines(stops)
            #expect(second.planarDrawing() == nil)
            #expect(second.rows == [0, 1, 2, 3] && second.links == 13)
        }
    }
#endif
