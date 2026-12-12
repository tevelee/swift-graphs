package enum Movement: String, Codable, CaseIterable {
    case up, right, down, left, upRight, downRight, downLeft, upLeft
}

package struct Cell: Codable, Hashable, Comparable {
    package let x, y: Int

    package init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }

    package static func < (lhs: Self, rhs: Self) -> Bool { (lhs.y, lhs.x) < (rhs.y, rhs.x) }
}

package struct GridQuery: Codable {
    package var width, height: Int
    package var directions: [Movement]
    package var cell: Cell

    package init(width: Int, height: Int, directions: [Movement], cell: Cell) {
        self.width = width
        self.height = height
        self.directions = directions
        self.cell = cell
    }
}

package enum NeighborhoodQuery: String, CaseIterable {
    case lookup, incoming, outgoing

    package var id: String { "gridNeighborhood/" + rawValue }
}

package struct Neighborhood: Codable, Equatable {
    package let neighbors: [Cell]
    package let degree: Int

    package init(_ neighbors: [Cell], degree: Int) {
        self.neighbors = neighbors.sorted()
        self.degree = degree
    }
}
