#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import OrderedCollections
    import Testing

    @testable import Graphs

    struct EdgeStorageBackendTests {
        @Test func cooDegreesDistinguishVacantSlotsFromNilVertices() {
            var store = COOEdgeStorage<Int?>()
            let retired = store.addEdge(from: nil, to: nil)
            _ = store.addEdge(from: nil, to: nil)
            _ = store.addEdge(from: nil, to: 1)
            _ = store.addEdge(from: nil, to: 1)
            store.remove(edge: retired)

            #expect(store.outDegree(of: nil) == 3)
            #expect(store.inDegree(of: nil) == 1)
            #expect(store.inDegree(of: 1) == 2)
            #expect(store.outDegree(of: 1) == 0)

            _ = store.addEdge(from: 1, to: nil)
            #expect(store.outDegree(of: 1) == 1)
            #expect(store.inDegree(of: nil) == 2)
            #expect(store.outDegree(of: nil) == 3)
        }

        @Test func binaryInDegreeCountsLiveChildPositions() {
            var store = BinaryEdgeStore<Int>()
            let left = store.addEdge(from: 1, to: 1)
            store.addEdge(from: 1, to: 1)
            store.addEdge(from: 2, to: 1)
            #expect(store.inDegree(of: 1) == 3)

            // A third child replaces the right child.
            store.addEdge(from: 1, to: 3)
            #expect(store.inDegree(of: 1) == 2)
            #expect(store.inDegree(of: 3) == 1)
            store.remove(edge: left)
            #expect(store.inDegree(of: 1) == 1)
            #expect(store.inDegree(of: 2) == 0)
        }

        @Test func cooAdjacencyList_basic() {
            var g = AdjacencyList.COO.Indexed()

            let u = g.addVertex()
            let v = g.addVertex()
            let w = g.addVertex()

            let uv = g.addEdge(from: u, to: v)!
            let uw = g.addEdge(from: u, to: w)!

            #expect(g.edgeCount == 2)
            #expect(Array(g.outgoingEdges(of: u)) == [uv, uw])
            #expect(Array(g.incomingEdges(of: v)) == [uv])
            #expect(Array(g.incomingEdges(of: w)) == [uw])
        }

        @Test(arguments: [1, 15, 16, 17, 64])
        func csrRowsAreCompleteSetsAfterRemovalAndReuse(width: Int) {
            var store = CSREdgeStorage<Int>()
            var row = (0 ..< width).map { store.addEdge(from: 0, to: $0 % 5) }
            _ = store.addEdge(from: 1, to: 0)
            store.remove(edge: row.removeFirst())
            row.append(store.addEdge(from: 0, to: 0))

            let edges = store.outgoingEdges(of: 0)
            #expect(edges.elementsEqual(row))
            #expect(edges == OrderedSet(row))
            #expect(row.indices.allSatisfy { edges.firstIndex(of: row[$0]) == $0 })
            #expect(!store.outgoingEdges(of: 1).contains(row[0]))
        }

        @Test func arrayRowsUseTheNativeTraversal() {
            struct ArrayRows: ContiguousOutgoingRows {
                typealias VertexDescriptor = Int
                typealias EdgeDescriptor = Int

                func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [1] : [] }
                func outgoingRow(of vertex: Int) -> ArraySlice<Int> { outgoingEdges(of: vertex)[...] }
                func source(of edge: Int) -> Int? { 0 }
                func destination(of edge: Int) -> Int? { edge }
            }

            let graph = ArrayRows()
            #expect(graph.contiguousOutgoingRows() == nil)
            #expect(graph.unweightedDistance(from: 0, to: 1) == 1)
            #expect(graph.reachableVertices(from: 0) == [0, 1])
        }

        @Test func compressedTraversalRowsKeepOrderAcrossEdits() throws {
            var graph = StorageBackedAdjacencyList(edgeStorage: CSREdgeStorage())
            let vertices = (0 ..< 130).map { _ in graph.addVertex() }
            for (source, destination) in zip(vertices, vertices.dropFirst()) {
                graph.addEdge(from: source, to: destination)
            }
            let middle = vertices[64]
            graph.addEdge(from: middle, to: middle)
            graph.addEdge(from: middle, to: vertices[65])
            let original = graph.outgoingEdges(of: middle)
            let rows = try #require(graph.contiguousOutgoingRows())
            #expect(rows(middle).elementsEqual(original))
            #expect(rows(vertices[129]).isEmpty)
            #expect(graph.unweightedDistances(from: vertices[0])[vertices[129]] == 129)
            #expect(graph.reachableVertices(from: vertices[0]) == Set(vertices))

            for edge in original { graph.remove(edge: edge) }
            graph.addEdge(from: vertices[129], to: vertices[0])
            let edited = try #require(graph.contiguousOutgoingRows())
            #expect(edited(middle).isEmpty)
            #expect(edited(vertices[129]).elementsEqual(graph.outgoingEdges(of: vertices[129])))
            #expect(rows(middle).elementsEqual(original))
            #expect(graph.reachableVertices(from: vertices[0]) == Set(vertices.prefix(65)))
            #expect(graph.unweightedDistance(from: vertices[0], to: vertices[129]) == nil)
        }

        @Test func csrEditsPreserveOrderAndSnapshotsAcrossRowBoundaries() {
            var store = CSREdgeStorage<Int>()
            let rows = 0 ..< 193
            let originals = rows.map { store.addEdge(from: $0, to: -1) }
            let snapshot = store
            for row in rows.reversed() {
                let loop = store.addEdge(from: row, to: row)
                let parallel = store.addEdge(from: row, to: -1)
                store.remove(edge: originals[row])
                let reused = store.addEdge(from: 192 - row, to: -2)
                #expect(reused == originals[row])
                #expect(store.outgoingEdges(of: row).contains(loop))
                #expect(store.outgoingEdges(of: row).contains(parallel))
            }
            for row in rows {
                let edges = Array(store.outgoingEdges(of: row))
                let destinations = edges.compactMap { store.endpoints(of: $0)?.destination }
                #expect(destinations == (row < 96 ? [-2, row, -1] : [row, -1, -2]))
                #expect(store.outDegree(of: row) == 3)
                #expect(Array(snapshot.outgoingEdges(of: row)) == [originals[row]])
            }
            #expect(Array(store.incomingEdges(of: -2)) == Array(originals.reversed()))
            #expect(store.inDegree(of: -1) == rows.count)
            #expect(store.edgeCount == 3 * rows.count)
            #expect(Array(snapshot.edges()) == originals)
        }

        @Test func csrEdgeSnapshotsKeepTheirOrderAcrossRemovalAndReuse() {
            var store = CSREdgeStorage<Int>()
            let first = store.addEdge(from: 0, to: 1)
            let loop = store.addEdge(from: 1, to: 1)
            let parallel = store.addEdge(from: 0, to: 1)
            let other = store.addEdge(from: 1, to: 2)
            let all = store.edges()
            let incoming = store.incomingEdges(of: 1)

            store.remove(edge: first)
            let reused = store.addEdge(from: 2, to: 2)
            #expect(reused == first)
            #expect(Array(store.edges()) == [loop, parallel, other, reused])
            #expect(Array(store.incomingEdges(of: 1)) == [loop, parallel])
            #expect(Array(store.incomingEdges(of: 2)) == [other, reused])

            store.remove(edge: parallel)
            store.remove(edge: loop)
            #expect(store.incomingEdges(of: 1).isEmpty)
            #expect(Array(all) == [first, loop, parallel, other])
            #expect(Array(incoming) == [first, loop, parallel])
        }

        @Test func csrAdjacencyList_basic() {
            var g = AdjacencyList.CSR.Indexed()

            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()

            g.addEdge(from: a, to: b)
            g.addEdge(from: a, to: c)
            g.addEdge(from: c, to: b)

            #expect(g.vertexCount == 3)
            #expect(g.edgeCount == 3)

            // Degrees and incidence
            #expect(g.outDegree(of: a) == 2)
            #expect(g.inDegree(of: b) == 2)
        }

        // MARK: - Edge removal

        @Test func cooAdjacencyList_edgeRemoval() {
            var g = AdjacencyList.COO.Indexed()
            let u = g.addVertex()
            let v = g.addVertex()
            let w = g.addVertex()
            let uv = g.addEdge(from: u, to: v)!
            let uw = g.addEdge(from: u, to: w)!

            #expect(g.edgeCount == 2)
            g.remove(edge: uv)
            #expect(g.edgeCount == 1)
            #expect(Array(g.outgoingEdges(of: u)) == [uw])
            #expect(Array(g.incomingEdges(of: v)).isEmpty, "v has no incoming edges after removal")
        }

        @Test func csrAdjacencyList_edgeRemoval() {
            var g = AdjacencyList.CSR.Indexed()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            let ab = g.addEdge(from: a, to: b)!
            _ = g.addEdge(from: a, to: c)!

            g.remove(edge: ab)
            #expect(g.edgeCount == 1)
            // After removal, edges() iterates only alive edges
            let remaining = Array(g.edges())
            #expect(remaining.count == 1)
            #expect(g.outDegree(of: a) == 1)
            #expect(g.inDegree(of: b) == 0, "b has no incoming edges after the only edge to it was removed")
        }

        // MARK: - BFS on COO/CSR backends

        @Test func cooAdjacencyList_bfsReachesAllVertices() {
            var g = AdjacencyList.COO.Indexed()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b)
            g.addEdge(from: b, to: c)

            let visited = BreadthFirstSearchVisits(on: g, from: a).map(\.currentVertex)
            #expect(visited == [a, b, c], "COO-backed BFS visits chain vertices in order")
        }

        @Test func csrAdjacencyList_bfsReachesAllVertices() {
            var g = AdjacencyList.CSR.Indexed()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b)
            g.addEdge(from: b, to: c)

            let visited = BreadthFirstSearchVisits(on: g, from: a).map(\.currentVertex)
            #expect(visited == [a, b, c], "CSR-backed BFS visits chain vertices in order")
        }

        // MARK: - Dijkstra on COO/CSR backends

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func cooAdjacencyList_dijkstraFindsShortestPath() {
                var g = AdjacencyList.COO.Indexed()
                let a = g.addVertex()
                let b = g.addVertex()
                let c = g.addVertex()
                g.addEdge(from: a, to: b) { $0.weight = 1.0 }
                g.addEdge(from: b, to: c) { $0.weight = 1.0 }
                g.addEdge(from: a, to: c) { $0.weight = 10.0 }

                // Shortest path from a to c should go through b (total cost 2, not direct cost 10)
                let path = g.shortestPath(from: a, to: c, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
                #expect(path != nil, "COO-backed Dijkstra must find a path from a to c")
                #expect(path?.vertices.count == 3, "Optimal path a→b→c visits 3 vertices")
                #expect(path?.vertices == [a, b, c], "COO-backed Dijkstra prefers a→b→c (cost 2) over a→c (cost 10)")
            }

            @Test func csrAdjacencyList_dijkstraFindsShortestPath() {
                var g = AdjacencyList.CSR.Indexed()
                let a = g.addVertex()
                let b = g.addVertex()
                let c = g.addVertex()
                g.addEdge(from: a, to: b) { $0.weight = 1.0 }
                g.addEdge(from: b, to: c) { $0.weight = 1.0 }
                g.addEdge(from: a, to: c) { $0.weight = 10.0 }

                let path = g.shortestPath(from: a, to: c, using: .dijkstra(weight: .nonnegative(.property(\.weight))))
                #expect(path != nil, "CSR-backed Dijkstra must find a path from a to c")
                #expect(path?.vertices.count == 3, "Optimal path a→b→c visits 3 vertices")
                #expect(path?.vertices == [a, b, c], "CSR-backed Dijkstra prefers a→b→c (cost 2) over a→c (cost 10)")
            }
        #endif

        // MARK: - Full edge enumeration

        @Test func cooAdjacencyList_edgesEnumeration() {
            var g = AdjacencyList.COO.Indexed()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b)
            g.addEdge(from: b, to: c)
            g.addEdge(from: a, to: c)

            let edges = Array(g.edges())
            #expect(edges.count == 3, "COO edges() enumerates all 3 edges")
            // endpoints(of:) must be correct for each edge
            for edge in edges {
                let src = g.source(of: edge)
                let dst = g.destination(of: edge)
                #expect(src != nil && dst != nil, "each edge has valid endpoints")
            }
        }

        @Test func csrAdjacencyList_edgesEnumeration() {
            var g = AdjacencyList.CSR.Indexed()
            let a = g.addVertex()
            let b = g.addVertex()
            let c = g.addVertex()
            g.addEdge(from: a, to: b)
            g.addEdge(from: b, to: c)
            g.addEdge(from: a, to: c)

            let edges = Array(g.edges())
            #expect(edges.count == 3, "CSR edges() enumerates all 3 edges")
            for edge in edges {
                #expect(g.source(of: edge) != nil)
                #expect(g.destination(of: edge) != nil)
            }
        }
    }
#endif
