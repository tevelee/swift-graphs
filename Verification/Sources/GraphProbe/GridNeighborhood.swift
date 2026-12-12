import Graphs
import VerificationEngine
import VerificationModel

extension Movement {
    fileprivate var direction: GridDirection {
        switch self {
            case .up: .up
            case .right: .right
            case .down: .down
            case .left: .left
            case .upRight: .upRight
            case .downRight: .downRight
            case .downLeft: .downLeft
            case .upLeft: .upLeft
        }
    }
}

extension NeighborhoodQuery {
    var worker: WorkerOperation {
        WorkerOperation(id) { (query: GridQuery) in self.observe(query) }
    }

    func observe(_ query: GridQuery) -> Neighborhood {
        let grid = GridGraph(width: query.width, height: query.height, allowedDirections: .init(query.directions.map(\.direction)))
        let vertex = GridGraph.Vertex(x: query.cell.x, y: query.cell.y)
        switch self {
            case .incoming:
                return Neighborhood(grid.incomingEdges(of: vertex).map { Cell($0.source.x, $0.source.y) }, degree: grid.inDegree(of: vertex))
            case .outgoing:
                return Neighborhood(grid.outgoingEdges(of: vertex).map { Cell($0.destination.x, $0.destination.y) }, degree: grid.outDegree(of: vertex))
            case .lookup:
                var neighbors: [Cell] = []
                for y in -1 ... query.height {
                    for x in -1 ... query.width {
                        if let edge = grid.edge(from: vertex, to: .init(x: x, y: y)) {
                            neighbors.append(Cell(edge.destination.x, edge.destination.y))
                        }
                    }
                }
                return Neighborhood(neighbors, degree: neighbors.count)
        }
    }
}
