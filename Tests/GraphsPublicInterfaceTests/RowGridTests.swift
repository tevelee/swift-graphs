#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    import Graphs
    import Testing

    struct RowGridTests {
        @Test func gridNeighborsFollowDirectionOrderAndCanBeReadAgain() {
            let grid = GridGraph(width: 3, height: 2, allowedDirections: [.right, .up, .downLeft])
            let vertices = Array(grid.vertices()) + [.init(x: -1, y: 1), .init(x: 3, y: 0)]
            for vertex in vertices {
                let successors = grid.successors(of: vertex)
                let predecessors = grid.predecessors(of: vertex)
                let outgoing = grid.outgoingEdges(of: vertex).map(\.destination)
                let incoming = grid.incomingEdges(of: vertex).map(\.source)
                #expect(successors.first(where: { _ in true }) == outgoing.first)
                #expect(predecessors.first(where: { _ in true }) == incoming.first)
                #expect(successors.elementsEqual(outgoing))
                #expect(predecessors.elementsEqual(incoming))
            }
        }

        @Test func raggedRowsExcludePaddingAndWallsFromBothDirections() {
            let rows = ["..#", ".", "#.."]
            let floor = GridGraph.cells(in: rows) { $0 == "." }
            let first = GridGraph.Vertex(x: 0, y: 0)
            let below = GridGraph.Vertex(x: 0, y: 1)
            let gap = GridGraph.Vertex(x: 1, y: 1)
            #expect(floor.vertexCount == 5)
            #expect(Array(floor.predecessors(of: below)) == [first])
            #expect(Array(floor.successors(of: below)) == [first])
            #expect(floor.outDegree(of: gap) == 0)
            #expect(floor.inDegree(of: .init(x: -1, y: 99)) == 0)
            #expect(floor.edges().allSatisfy { $0.source != gap && $0.destination != gap })
        }

        @Test func directionAndEmptyRowsArePreserved() {
            let grid = GridGraph.cells(in: [[0], [1, 0], [], [0]], allowedDirections: [.downRight]) { $0 == 0 }
            #expect(Array(grid.successors(of: .init(x: 0, y: 0))) == [.init(x: 1, y: 1)])
            #expect(grid.inDegree(of: .init(x: 0, y: 3)) == 0)
            for rows: [[Int]] in [[], [[], []]] {
                let empty = GridGraph.cells(in: rows) { _ in true }
                #expect(empty.vertexCount == 0 && empty.edgeCount == 0)
                #expect(Array(empty.base.vertices()).isEmpty && Array(empty.base.edges()).isEmpty)
            }
        }
    }
#endif
