#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES

    import Testing

    @testable import Graphs

    // MARK: - PathGraph Tests

    struct PathGraphTests {
        @Test func vertexAndEdgeCounts() {
            let g = PathGraph(vertexCount: 5)
            #expect(g.vertexCount == 5)
            #expect(g.edgeCount == 4)
        }

        @Test func singleVertex() {
            let g = PathGraph(vertexCount: 1)
            #expect(g.vertexCount == 1)
            #expect(g.edgeCount == 0)
            #expect(Array(g.edges()).isEmpty)
        }

        @Test func edgesAreCorrect() {
            let g = PathGraph(vertexCount: 4)
            let edgeList = Array(g.edges())
            #expect(edgeList.count == 3)
            #expect(edgeList[0] == SimpleEdge(source: 0, destination: 1))
            #expect(edgeList[1] == SimpleEdge(source: 1, destination: 2))
            #expect(edgeList[2] == SimpleEdge(source: 2, destination: 3))
        }

        @Test func outgoingEdges() {
            let g = PathGraph(vertexCount: 5)
            #expect(Array(g.outgoingEdges(of: 0)) == [SimpleEdge(source: 0, destination: 1)])
            #expect(Array(g.outgoingEdges(of: 4)).isEmpty)
        }

        @Test func incomingEdges() {
            let g = PathGraph(vertexCount: 5)
            #expect(Array(g.incomingEdges(of: 0)).isEmpty)
            #expect(Array(g.incomingEdges(of: 3)) == [SimpleEdge(source: 2, destination: 3)])
        }

        @Test func edgeLookup() {
            let g = PathGraph(vertexCount: 5)
            #expect(g.edge(from: 1, to: 2) != nil)
            #expect(g.edge(from: 2, to: 1) == nil)  // no reverse edge
            #expect(g.edge(from: 0, to: 2) == nil)  // not adjacent
            #expect(g.edge(from: 4, to: 5) == nil)  // out of range
        }

        @Test func degrees() {
            let g = PathGraph(vertexCount: 5)
            #expect(g.outDegree(of: 0) == 1)
            #expect(g.outDegree(of: 4) == 0)
            #expect(g.inDegree(of: 0) == 0)
            #expect(g.inDegree(of: 4) == 1)
        }

        @Test func vertices() {
            let g = PathGraph(vertexCount: 5)
            #expect(Array(g.vertices()) == [0, 1, 2, 3, 4])
        }
    }

    // MARK: - CycleGraph Tests

    struct CycleGraphTests {
        @Test func vertexAndEdgeCounts() {
            let g = CycleGraph(vertexCount: 5)
            #expect(g.vertexCount == 5)
            #expect(g.edgeCount == 5)
        }

        @Test func wrapsAround() {
            let g = CycleGraph(vertexCount: 4)
            let edgeList = Array(g.edges())
            #expect(edgeList.count == 4)
            #expect(edgeList[3] == SimpleEdge(source: 3, destination: 0))
        }

        @Test func edgesAreCorrect() {
            let g = CycleGraph(vertexCount: 3)
            let edgeList = Array(g.edges())
            #expect(edgeList.count == 3)
            #expect(edgeList[0] == SimpleEdge(source: 0, destination: 1))
            #expect(edgeList[1] == SimpleEdge(source: 1, destination: 2))
            #expect(edgeList[2] == SimpleEdge(source: 2, destination: 0))
        }

        @Test func edgeLookup() {
            let g = CycleGraph(vertexCount: 5)
            #expect(g.edge(from: 4, to: 0) != nil)  // wrap-around edge
            #expect(g.edge(from: 0, to: 4) == nil)  // reverse not present
            #expect(g.edge(from: 0, to: 2) == nil)  // skip not present
        }

        @Test func degrees() {
            let g = CycleGraph(vertexCount: 5)
            for v in 0 ..< 5 {
                #expect(g.outDegree(of: v) == 1)
                #expect(g.inDegree(of: v) == 1)
            }
        }

        @Test func singleVertex() {
            let g = CycleGraph(vertexCount: 1)
            let edgeList = Array(g.edges())
            #expect(edgeList.count == 1)
            // Self-loop: 0→0
            #expect(edgeList[0] == SimpleEdge(source: 0, destination: 0))
        }
    }

    // MARK: - StarGraph Tests

    struct StarGraphTests {
        @Test func vertexAndEdgeCounts() {
            let g = StarGraph(leafCount: 5)
            #expect(g.vertexCount == 6)  // 5 leaves + 1 hub
            #expect(g.edgeCount == 5)
        }

        @Test func hubIndex() {
            let g = StarGraph(leafCount: 4)
            #expect(g.hub == 4)
        }

        @Test func hubHasAllOutgoing() {
            let g = StarGraph(leafCount: 4)
            let outgoing = Array(g.outgoingEdges(of: g.hub))
            #expect(outgoing.count == 4)
            for i in 0 ..< 4 {
                #expect(outgoing[i] == SimpleEdge(source: 4, destination: i))
            }
        }

        @Test func leavesHaveNoOutgoing() {
            let g = StarGraph(leafCount: 4)
            for leaf in 0 ..< 4 {
                #expect(Array(g.outgoingEdges(of: leaf)).isEmpty)
            }
        }

        @Test func leavesHaveOneIncoming() {
            let g = StarGraph(leafCount: 4)
            for leaf in 0 ..< 4 {
                let incoming = Array(g.incomingEdges(of: leaf))
                #expect(incoming.count == 1)
                #expect(incoming[0] == SimpleEdge(source: 4, destination: leaf))
            }
        }

        @Test func hubHasNoIncoming() {
            let g = StarGraph(leafCount: 4)
            #expect(Array(g.incomingEdges(of: g.hub)).isEmpty)
        }

        @Test func edgeLookup() {
            let g = StarGraph(leafCount: 5)
            #expect(g.edge(from: g.hub, to: 0) != nil)
            #expect(g.edge(from: g.hub, to: 4) != nil)
            #expect(g.edge(from: 0, to: g.hub) == nil)
            #expect(g.edge(from: g.hub, to: 5) == nil)  // hub to itself
        }

        @Test func degrees() {
            let g = StarGraph(leafCount: 5)
            #expect(g.outDegree(of: g.hub) == 5)
            for leaf in 0 ..< 5 {
                #expect(g.outDegree(of: leaf) == 0)
                #expect(g.inDegree(of: leaf) == 1)
            }
            #expect(g.inDegree(of: g.hub) == 0)
        }
    }

    // MARK: - WheelGraph Tests

    struct WheelGraphTests {
        @Test func vertexAndEdgeCounts() {
            let g = WheelGraph(spokeCount: 5)
            #expect(g.vertexCount == 6)  // 5 rim + 1 hub
            #expect(g.edgeCount == 10)  // 5 spokes + 5 cycle
        }

        @Test func hubIndex() {
            let g = WheelGraph(spokeCount: 4)
            #expect(g.hub == 4)
        }

        @Test func hubHasNSpokes() {
            let g = WheelGraph(spokeCount: 5)
            let outgoing = Array(g.outgoingEdges(of: g.hub))
            #expect(outgoing.count == 5)
        }

        @Test func rimVertexHasOneCycleEdge() {
            let g = WheelGraph(spokeCount: 5)
            let outgoing = Array(g.outgoingEdges(of: 0))
            #expect(outgoing.count == 1)
            #expect(outgoing[0] == SimpleEdge(source: 0, destination: 1))
        }

        @Test func rimWrapAround() {
            let g = WheelGraph(spokeCount: 5)
            let outgoing = Array(g.outgoingEdges(of: 4))
            #expect(outgoing.count == 1)
            #expect(outgoing[0] == SimpleEdge(source: 4, destination: 0))
        }

        @Test func rimVertexHasTwoIncoming() {
            let g = WheelGraph(spokeCount: 5)
            for v in 0 ..< 5 {
                let incoming = Array(g.incomingEdges(of: v))
                #expect(incoming.count == 2)
            }
        }

        @Test func hubHasNoIncoming() {
            let g = WheelGraph(spokeCount: 5)
            #expect(Array(g.incomingEdges(of: g.hub)).isEmpty)
        }

        @Test func edgeLookup() {
            let g = WheelGraph(spokeCount: 5)
            #expect(g.edge(from: g.hub, to: 3) != nil)  // spoke
            #expect(g.edge(from: 2, to: 3) != nil)  // cycle edge
            #expect(g.edge(from: 3, to: 2) == nil)  // reverse not present
            #expect(g.edge(from: 0, to: g.hub) == nil)  // leaf to hub not present
        }

        @Test func edgeListCount() {
            let g = WheelGraph(spokeCount: 6)
            #expect(Array(g.edges()).count == g.edgeCount)
        }
    }

    // MARK: - LadderGraph Tests

    struct LadderGraphTests {
        @Test func vertexAndEdgeCounts() {
            let g = LadderGraph(rungCount: 4)
            #expect(g.vertexCount == 8)
            #expect(g.edgeCount == 10)  // 3*4-2 = 10
        }

        @Test func edgeCountFormula() {
            for n in 1 ... 6 {
                let g = LadderGraph(rungCount: n)
                let counted = Array(g.edges()).count
                #expect(counted == g.edgeCount)
            }
        }

        @Test func topPathEdges() {
            let g = LadderGraph(rungCount: 3)
            // Top: 0→1, 1→2
            #expect(g.edge(from: 0, to: 1) != nil)
            #expect(g.edge(from: 1, to: 2) != nil)
        }

        @Test func bottomPathEdges() {
            let g = LadderGraph(rungCount: 3)
            // Bottom: 3→4, 4→5
            #expect(g.edge(from: 3, to: 4) != nil)
            #expect(g.edge(from: 4, to: 5) != nil)
        }

        @Test func rungEdges() {
            let g = LadderGraph(rungCount: 3)
            // Rungs: 0→3, 1→4, 2→5
            #expect(g.edge(from: 0, to: 3) != nil)
            #expect(g.edge(from: 1, to: 4) != nil)
            #expect(g.edge(from: 2, to: 5) != nil)
        }

        @Test func noReverseEdges() {
            let g = LadderGraph(rungCount: 3)
            #expect(g.edge(from: 1, to: 0) == nil)
            #expect(g.edge(from: 3, to: 0) == nil)
        }

        @Test func outDegrees() {
            let g = LadderGraph(rungCount: 4)
            // Top rail: first 3 have degree 2 (path + rung), last has degree 1 (rung only)
            #expect(g.outDegree(of: 0) == 2)
            #expect(g.outDegree(of: 3) == 1)
            // Bottom rail: first 3 have degree 1 (path only), last has degree 0
            #expect(g.outDegree(of: 4) == 1)
            #expect(g.outDegree(of: 7) == 0)
        }
    }

    // MARK: - HypercubeGraph Tests

    struct HypercubeGraphTests {
        @Test func dimension0() {
            let g = HypercubeGraph(dimension: 0)
            #expect(g.vertexCount == 1)
            #expect(g.edgeCount == 0)
        }

        @Test func dimension1() {
            let g = HypercubeGraph(dimension: 1)
            #expect(g.vertexCount == 2)
            #expect(g.edgeCount == 1)
            #expect(g.edge(from: 0, to: 1) != nil)
            #expect(g.edge(from: 1, to: 0) == nil)  // directed upward only
        }

        @Test func dimension2() {
            let g = HypercubeGraph(dimension: 2)
            #expect(g.vertexCount == 4)
            #expect(g.edgeCount == 4)
        }

        @Test func dimension3() {
            let g = HypercubeGraph(dimension: 3)
            #expect(g.vertexCount == 8)
            #expect(g.edgeCount == 12)  // 3 * 2^(3-1) = 12 directed edges
        }

        @Test func edgesAreBitFlips() {
            let g = HypercubeGraph(dimension: 3)
            // Vertex 0b000 should connect to 0b001, 0b010, 0b100
            let outgoing = Array(g.outgoingEdges(of: 0b000)).map(\.destination)
            #expect(outgoing.contains(0b001))
            #expect(outgoing.contains(0b010))
            #expect(outgoing.contains(0b100))
            #expect(outgoing.count == 3)
        }

        @Test func topVertexHasNoOutgoing() {
            let g = HypercubeGraph(dimension: 3)
            // Vertex 0b111 = 7 has all bits set, no upward edges
            #expect(Array(g.outgoingEdges(of: 7)).isEmpty)
        }

        @Test func outDegreeEqualsZeroBits() {
            let g = HypercubeGraph(dimension: 4)
            // Vertex 0b0110 = 6: has 2 zero-bits, so out-degree = 2
            #expect(g.outDegree(of: 0b0110) == 2)
            // Vertex 0b0000 = 0: 4 zero-bits, out-degree = 4
            #expect(g.outDegree(of: 0b0000) == 4)
        }

        @Test func edgeListCount() {
            for d in 0 ... 4 {
                let g = HypercubeGraph(dimension: d)
                let counted = Array(g.edges()).count
                #expect(counted == g.edgeCount)
            }
        }

        @Test func edgeLookupUpward() {
            let g = HypercubeGraph(dimension: 3)
            #expect(g.edge(from: 0b000, to: 0b001) != nil)
            #expect(g.edge(from: 0b001, to: 0b000) == nil)  // downward not valid
            #expect(g.edge(from: 0b000, to: 0b011) == nil)  // 2-bit difference
        }
    }

    // MARK: - CompleteBipartiteGraph Tests

    struct CompleteBipartiteGraphTests {
        @Test func vertexAndEdgeCounts() {
            let g = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
            #expect(g.vertexCount == 7)
            #expect(g.edgeCount == 12)
        }

        @Test func allEdgesFromLeftToRight() {
            let g = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
            let edgeList = Array(g.edges())
            #expect(edgeList.count == 12)
            for edge in edgeList {
                #expect(edge.source < 3)  // left vertex
                #expect(edge.destination >= 3)  // right vertex
                #expect(edge.destination < 7)
            }
        }

        @Test func leftOutDegree() {
            let g = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
            for left in 0 ..< 3 {
                #expect(g.outDegree(of: left) == 4)
            }
        }

        @Test func rightOutDegree() {
            let g = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
            for right in 3 ..< 7 {
                #expect(g.outDegree(of: right) == 0)
            }
        }

        @Test func rightInDegree() {
            let g = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
            for right in 3 ..< 7 {
                #expect(g.inDegree(of: right) == 3)
            }
        }

        @Test func edgeLookup() {
            let g = CompleteBipartiteGraph(leftCount: 2, rightCount: 3)
            #expect(g.edge(from: 0, to: 2) != nil)
            #expect(g.edge(from: 1, to: 4) != nil)
            #expect(g.edge(from: 2, to: 0) == nil)  // right to left not present
            #expect(g.edge(from: 0, to: 1) == nil)  // left to left not present
        }

        @Test func rightVerticesAreIndexedAfterLeft() {
            let g = CompleteBipartiteGraph(leftCount: 3, rightCount: 4)
            // Right vertices are m..<m+n
            let rightVertices = Array(g.incomingEdges(of: 3)).map(\.destination)
            #expect(rightVertices.allSatisfy { $0 == 3 })
        }

        @Test func edgeCountK22() {
            let g = CompleteBipartiteGraph(leftCount: 2, rightCount: 2)
            #expect(g.edgeCount == 4)
            #expect(Array(g.edges()).count == 4)
        }
    }

    // MARK: - PetersenGraph Tests

    struct PetersenGraphTests {
        @Test func vertexCount() {
            let g = PetersenGraph()
            #expect(g.vertexCount == 10)
        }

        @Test func edgeCount() {
            let g = PetersenGraph()
            // 15 undirected edges × 2 directions = 30 directed edges
            #expect(g.edgeCount == 30)
        }

        @Test func allVerticesHaveDegree3() {
            let g = PetersenGraph()
            for v in 0 ..< 10 {
                #expect(g.outDegree(of: v) == 3)
                #expect(g.inDegree(of: v) == 3)
            }
        }

        @Test func outerCycleEdgesPresent() {
            let g = PetersenGraph()
            // Outer cycle: 0-1-2-3-4-0
            #expect(g.edge(from: 0, to: 1) != nil)
            #expect(g.edge(from: 1, to: 2) != nil)
            #expect(g.edge(from: 2, to: 3) != nil)
            #expect(g.edge(from: 3, to: 4) != nil)
            #expect(g.edge(from: 4, to: 0) != nil)
        }

        @Test func innerPentagramEdgesPresent() {
            let g = PetersenGraph()
            // Inner pentagram: 5-7-9-6-8-5
            #expect(g.edge(from: 5, to: 7) != nil)
            #expect(g.edge(from: 7, to: 9) != nil)
            #expect(g.edge(from: 9, to: 6) != nil)
            #expect(g.edge(from: 6, to: 8) != nil)
            #expect(g.edge(from: 8, to: 5) != nil)
        }

        @Test func spokeEdgesPresent() {
            let g = PetersenGraph()
            // Spokes: 0-5, 1-6, 2-7, 3-8, 4-9
            for i in 0 ..< 5 {
                #expect(g.edge(from: i, to: i + 5) != nil)
                #expect(g.edge(from: i + 5, to: i) != nil)
            }
        }

        @Test func nonEdgesAbsent() {
            let g = PetersenGraph()
            // Outer cycle non-adjacencies
            #expect(g.edge(from: 0, to: 2) == nil)
            #expect(g.edge(from: 0, to: 3) == nil)
            // Inner non-adjacencies
            #expect(g.edge(from: 5, to: 6) == nil)
        }

        @Test func edgeListHasCorrectCount() {
            let g = PetersenGraph()
            let counted = Array(g.edges()).count
            #expect(counted == 30)
        }

        @Test func adjacentVerticesCount() {
            let g = PetersenGraph()
            for v in 0 ..< 10 {
                let adj = Array(g.adjacentVertices(of: v))
                #expect(adj.count == 3)
            }
        }
    }

    // MARK: - Boundaries

    /// Compares each family with its definition, including at positions just outside the vertices.
    struct GraphFamilyBoundaryTests {
        typealias Family = IncidenceGraph<Int, SimpleEdge<Int>> & BidirectionalGraph & VertexListGraph & EdgeListGraph & EdgeLookupGraph & AdjacencyGraph

        private func check(_ graph: some Family, vertexCount: Int, edges pairs: [(Int, Int)]) {
            let expected = Set(pairs.map { SimpleEdge(source: $0.0, destination: $0.1) })
            #expect(Array(graph.vertices()) == Array(0 ..< vertexCount))
            #expect(Set(graph.edges()) == expected)
            #expect(Array(graph.edges()).count == expected.count)
            #expect(graph.edgeCount == expected.count)
            let positions = -3 ... vertexCount + 3
            for vertex in positions {
                let outgoing = expected.filter { $0.source == vertex }
                let incoming = expected.filter { $0.destination == vertex }
                #expect(Set(graph.outgoingEdges(of: vertex)) == outgoing, "outgoing edges of \(vertex)")
                #expect(Set(graph.incomingEdges(of: vertex)) == incoming, "incoming edges of \(vertex)")
                #expect(graph.outDegree(of: vertex) == outgoing.count, "out-degree of \(vertex)")
                #expect(graph.inDegree(of: vertex) == incoming.count, "in-degree of \(vertex)")
                #expect(Set(graph.adjacentVertices(of: vertex)) == Set(outgoing.map(\.destination)), "neighbors of \(vertex)")
                for other in positions {
                    let edge = SimpleEdge(source: vertex, destination: other)
                    #expect(graph.edge(from: vertex, to: other) == (expected.contains(edge) ? edge : nil), "edge from \(vertex) to \(other)")
                }
            }
        }

        @Test func cyclePredecessorsWrapOnlyAtZero() {
            let cycle = CycleGraph(vertexCount: .max)
            #expect(cycle.incomingEdges(of: 0).map(\.source) == [Int.max - 1])
            #expect(cycle.incomingEdges(of: 1).map(\.source) == [0])
            #expect(cycle.reversed().outgoingEdges(of: Int.max - 1).map(\.source) == [Int.max - 2])

            let wheel = WheelGraph(spokeCount: Int.max - 1)
            #expect(wheel.incomingEdges(of: 0).map(\.source) == [wheel.hub, wheel.hub - 1])
            #expect(wheel.incomingEdges(of: wheel.hub - 1).map(\.source) == [wheel.hub, wheel.hub - 2])
        }

        @Test func wheelIteratorReachesTheRimWithoutDoublingTheSpokeCount() {
            let n = Int.max / 2 + 1
            var edges = WheelGraph(spokeCount: n).edges().makeIterator()
            edges.spoke = n - 1
            #expect(edges.next() == SimpleEdge(source: n, destination: n - 1))
            #expect(edges.next() == SimpleEdge(source: 0, destination: 1))
            edges.rim = n - 1
            #expect(edges.next() == SimpleEdge(source: n - 1, destination: 0))
            #expect(edges.next() == nil)
        }

        @Test func largestRepresentableLadderEdgeCountIncludesTheLastRung() {
            let n = Int.max / 3 + 1
            let ladder = LadderGraph(rungCount: n)
            #expect(ladder.edgeCount == Int.max)
            // Advance directly to the last rung without consuming the two rails.
            var edges = ladder.edges().makeIterator()
            edges.top = n - 1
            edges.bottom = n - 1
            edges.rung = n - 1
            #expect(edges.next() == SimpleEdge(source: n - 1, destination: 2 * n - 1))
            #expect(edges.next() == nil)
        }

        @Test func ladderOffsetsReachTheLastRepresentableVertex() {
            let n = Int.max / 2 + 1
            let ladder = LadderGraph(rungCount: n)
            #expect(ladder.adjacentVertices(of: n - 1).elementsEqual([Int.max]))
            #expect(ladder.outgoingEdges(of: Int.max - 1).map(\.destination) == [Int.max])
            #expect(ladder.incomingEdges(of: .max).map(\.source) == [n - 1, Int.max - 1])
            #expect(ladder.inDegree(of: .max) == 2)
            #expect(ladder.outDegree(of: .max) == 0)
            #expect(ladder.inDegree(of: .min) == 0)
        }

        @Test func rightPartitionQueriesUseTheLocalOffset() {
            let graph = CompleteBipartiteGraph(leftCount: 1, rightCount: .max)
            #expect(graph.partition(of: .min) == nil)
            #expect(graph.partition(of: 0) == .left)
            #expect(graph.partition(of: .max) == .right)
            #expect(graph.incomingEdges(of: .max).map(\.source) == [0])
            #expect(graph.inDegree(of: .max) == 1)
        }

        @Test(arguments: 1 ... 5) func path(n: Int) {
            check(PathGraph(vertexCount: n), vertexCount: n, edges: (0 ..< n - 1).map { ($0, $0 + 1) })
        }

        @Test(arguments: 1 ... 5) func cycle(n: Int) {
            check(CycleGraph(vertexCount: n), vertexCount: n, edges: (0 ..< n).map { ($0, ($0 + 1) % n) })
        }

        @Test(arguments: 1 ... 5) func wheel(n: Int) {
            let spokes = (0 ..< n).map { (n, $0) }
            let rim = (0 ..< n).map { ($0, ($0 + 1) % n) }
            check(WheelGraph(spokeCount: n), vertexCount: n + 1, edges: spokes + rim)
        }

        @Test(arguments: 0 ... 4) func star(n: Int) {
            check(StarGraph(leafCount: n), vertexCount: n + 1, edges: (0 ..< n).map { (n, $0) })
        }

        @Test(arguments: 0 ... 3, 0 ... 3) func completeBipartite(m: Int, n: Int) {
            let edges = (0 ..< m).flatMap { left in (0 ..< n).map { (left, m + $0) } }
            check(CompleteBipartiteGraph(leftCount: m, rightCount: n), vertexCount: m + n, edges: edges)
        }

        @Test(arguments: 1 ... 5) func ladder(n: Int) {
            var edges = (0 ..< n).map { ($0, n + $0) }
            for i in 0 ..< n - 1 {
                edges.append((i, i + 1))
                edges.append((n + i, n + i + 1))
            }
            check(LadderGraph(rungCount: n), vertexCount: 2 * n, edges: edges)
        }

        @Test(arguments: 0 ... 4) func hypercube(dimension: Int) {
            let count = 1 << dimension
            var edges: [(Int, Int)] = []
            for vertex in 0 ..< count {
                for bit in 0 ..< dimension where vertex & (1 << bit) == 0 { edges.append((vertex, vertex | (1 << bit))) }
            }
            check(HypercubeGraph(dimension: dimension), vertexCount: count, edges: edges)
        }

        @Test func petersen() {
            var links: [(Int, Int)] = []
            for i in 0 ..< 5 {
                links.append((i, (i + 1) % 5))
                links.append((5 + i, 5 + (i + 2) % 5))
                links.append((i, 5 + i))
            }
            check(PetersenGraph(), vertexCount: 10, edges: links + links.map { ($0.1, $0.0) })
        }
    }

#endif
