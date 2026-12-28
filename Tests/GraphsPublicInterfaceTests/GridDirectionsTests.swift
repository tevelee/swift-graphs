#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    import Graphs
    import Testing

    @Test func gridDirectionsKeepPresetAndCustomOrder() {
        let horizontal: GridGraph.Directions = .horizontal
        let vertical: GridGraph.Directions = .vertical
        let sides: UniqueElements<GridDirection> = GridGraph.Directions.orthogonal
        #expect(Array(sides) == Array(horizontal) + Array(vertical))
        #expect(Array(GridGraph.Directions.all) == Array(sides) + Array(GridGraph.Directions.diagonal))

        let turns: GridGraph.Directions = [.down, .right, .up]
        let floor = GridGraph(width: 3, height: 3, allowedDirections: turns)
        let center = GridGraph.Vertex(x: 1, y: 1)
        let order = floor.outgoingEdges(of: center).map(\.destination)
        #expect(order == [.init(x: 1, y: 2), .init(x: 2, y: 1), .init(x: 1, y: 0)])

        let rooms = GridGraph.cells(in: ["...", "...", ".#."], allowedDirections: turns) { $0 == "." }
        #expect(rooms.outgoingEdges(of: center).map(\.destination) == Array(order.dropFirst()))
    }
#endif
