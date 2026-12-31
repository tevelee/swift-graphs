#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    import OrderedCollections

    /// A grid graph implementation where vertices are arranged in a rectangular grid.
    ///
    /// Grid graphs are useful for pathfinding in 2D environments like game maps,
    /// image processing, or any scenario where movement is constrained to a grid.
    /// Each vertex represents a grid cell, and edges connect adjacent cells.
    ///
    /// The vertex, edge and incidence sequences are `Sendable`. Each iterator
    /// copy resumes independently at its saved position.
    public struct GridGraph: Graph {
        /// A vertex in the grid graph representing a grid cell.
        public struct Vertex: Hashable {
            /// The x-coordinate of the grid cell.
            public let x: Int

            /// The y-coordinate of the grid cell.
            public let y: Int

            /// Creates a new grid vertex.
            ///
            /// - Parameters:
            ///   - x: The x-coordinate
            ///   - y: The y-coordinate
            @inlinable
            public init(x: Int, y: Int) {
                self.x = x
                self.y = y
            }

            @inlinable
            public func _rawHashValue(seed: Int) -> Int { descriptorHash(y, seed: descriptorHash(x, seed: seed)) }

            @inlinable
            func isInside(width: Int, height: Int) -> Bool {
                x >= 0 && x < width && y >= 0 && y < height
            }
        }

        /// An edge in the grid graph connecting two adjacent grid cells.
        public struct Edge: Hashable {
            /// The source vertex of the edge.
            public let source: Vertex

            /// The destination vertex of the edge.
            public let destination: Vertex

            /// Creates a new grid edge.
            ///
            /// - Parameters:
            ///   - source: The source vertex
            ///   - destination: The destination vertex
            @inlinable
            public init(source: Vertex, destination: Vertex) {
                self.source = source
                self.destination = destination
            }

            @inlinable
            public func _rawHashValue(seed: Int) -> Int {
                destination._rawHashValue(seed: source._rawHashValue(seed: seed))
            }
        }

        public typealias VertexDescriptor = Vertex
        public typealias EdgeDescriptor = Edge

        /// The ordered set of moves a grid allows. Use `.orthogonal` for the four sides
        /// of a cell, `.diagonal` for the four corners, or `.all` for both.
        /// Supply an array literal to choose the order in which neighbors are visited.
        public typealias Directions = UniqueElements<GridDirection>

        /// The width of the grid (number of columns).
        public let width: Int

        /// The height of the grid (number of rows).
        public let height: Int

        /// The allowed movement directions in the grid.
        public let allowedDirections: Directions

        /// Creates a new grid graph.
        ///
        /// A nonpositive width or height describes an empty grid.
        ///
        /// - Parameters:
        ///   - width: The width of the grid
        ///   - height: The height of the grid
        ///   - allowedDirections: The allowed movement directions (defaults to orthogonal)
        @inlinable
        public init(width: Int, height: Int, allowedDirections: Directions = .orthogonal) {
            self.width = width
            self.height = height
            self.allowedDirections = allowedDirections
        }
    }

    extension GridGraph {
        /// Builds a filtered grid from rows of cells, with zero-based x (column) and y (row) coordinates.
        /// Missing cells in a short row are excluded. Rows are stored for indexed access, and the
        /// predicate is evaluated when the view is queried. Movement defaults to the four orthogonal directions.
        /// Checking edge membership tests at most the two endpoint cells. A move outside
        /// the grid or in a disallowed direction skips the cell predicate entirely.
        @inlinable
        public static func cells<Rows: Sequence>(
            in rows: Rows,
            allowedDirections: Directions = .orthogonal,
            where includeCell: @escaping (Rows.Element.Element) -> Bool
        ) -> FilteredGraphView<GridGraph> where Rows.Element: Sequence {
            let cells = rows.map { Array($0) }
            let width = cells.lazy.map(\.count).max() ?? 0
            return GridGraph(width: width, height: cells.count, allowedDirections: allowedDirections).filterVertices { vertex in
                guard cells.indices.contains(vertex.y) else { return false }
                let row = cells[vertex.y]
                return row.indices.contains(vertex.x) && includeCell(row[vertex.x])
            }
        }
    }

    extension GridGraph: VertexListGraph {
        /// A collection of vertices in the grid graph.
        public struct Vertices: Sequence, Sendable {
            @usableFromInline
            let width: Int
            @usableFromInline
            let height: Int

            @inlinable
            init(width: Int, height: Int) {
                self.width = width
                self.height = height
            }

            @inlinable
            public func makeIterator() -> Iterator {
                Iterator(width: width, height: height)
            }

            // `contains(_:)` asks for this shortcut before it visits every cell.
            @inlinable
            public func _customContainsEquatableElement(_ element: GridGraph.Vertex) -> Bool? {
                element.isInside(width: width, height: height)
            }

            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline
                let width: Int
                @usableFromInline
                let height: Int
                @usableFromInline
                var currentX: Int = 0
                @usableFromInline
                var currentY: Int = 0

                @inlinable
                init(width: Int, height: Int) {
                    self.width = width
                    self.height = height
                }

                @inlinable
                public mutating func next() -> GridGraph.Vertex? {
                    guard width > 0, currentY < height else { return nil }
                    let vertex = GridGraph.Vertex(x: currentX, y: currentY)
                    currentX += 1
                    if currentX >= width {
                        currentX = 0
                        currentY += 1
                    }
                    return vertex
                }
            }
        }

        @inlinable
        public func vertices() -> Vertices { .init(width: width, height: height) }

        @inlinable
        public var vertexCount: Int {
            guard width > 0, height > 0 else { return 0 }
            return width * height
        }
    }

    extension GridGraph: IncidenceGraph {
        /// A collection of outgoing edges from a vertex in the grid graph.
        public struct OutgoingEdges: Sequence, Sendable {
            @usableFromInline
            let vertex: GridGraph.Vertex
            @usableFromInline
            let width: Int
            @usableFromInline
            let height: Int
            @usableFromInline
            let directions: Directions

            @inlinable
            init(vertex: GridGraph.Vertex, width: Int, height: Int, directions: Directions) {
                self.vertex = vertex
                self.width = width
                self.height = height
                self.directions = directions
            }

            @inlinable
            public func makeIterator() -> Iterator {
                Iterator(vertex: vertex, width: width, height: height, directions: directions)
            }

            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline
                let vertex: GridGraph.Vertex
                @usableFromInline
                let width: Int
                @usableFromInline
                let height: Int
                @usableFromInline
                let directions: Directions
                @usableFromInline
                var currentIndex: Int = 0

                @inlinable
                init(vertex: GridGraph.Vertex, width: Int, height: Int, directions: Directions) {
                    self.vertex = vertex
                    self.width = width
                    self.height = height
                    self.directions = directions
                    if !vertex.isInside(width: width, height: height) { currentIndex = directions.count }
                }

                @inlinable
                public mutating func next() -> GridGraph.Edge? {
                    while currentIndex < directions.count {
                        defer { currentIndex += 1 }
                        let direction = directions[directions.index(directions.startIndex, offsetBy: currentIndex)]
                        let (deltaX, deltaY) = GridGraph.delta(for: direction)
                        let nextX = vertex.x + deltaX
                        let nextY = vertex.y + deltaY
                        if nextX >= 0 && nextX < width && nextY >= 0 && nextY < height {
                            return GridGraph.Edge(source: vertex, destination: .init(x: nextX, y: nextY))
                        }
                    }
                    return nil
                }
            }
        }

        /// Visits successors lazily in the order of the allowed directions.
        @inlinable
        public func successors(of vertex: Vertex) -> some Sequence<Vertex> {
            outgoingEdges(of: vertex).lazy.map(\.destination)
        }

        @inlinable
        public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
            .init(vertex: vertex, width: width, height: height, directions: allowedDirections)
        }

        @inlinable
        public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }

        @inlinable
        public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

        @inlinable
        public func outDegree(of vertex: VertexDescriptor) -> Int {
            guard vertex.isInside(width: width, height: height) else { return 0 }
            var degree = 0
            for direction in allowedDirections {
                let (deltaX, deltaY) = GridGraph.delta(for: direction)
                let nextX = vertex.x + deltaX
                let nextY = vertex.y + deltaY
                if nextX >= 0 && nextX < width && nextY >= 0 && nextY < height {
                    degree += 1
                }
            }
            return degree
        }
    }

    extension GridGraph: AdjacencyGraph {
        /// Lists in-bounds neighbors in the order of the allowed directions.
        @inlinable
        public func adjacentVertices(of vertex: Vertex) -> some Sequence<Vertex> {
            successors(of: vertex)
        }
    }

    extension GridGraph: BidirectionalGraph {
        /// A collection of incoming edges to a vertex in the grid graph.
        public struct IncomingEdges: Sequence, Sendable {
            @usableFromInline
            let vertex: GridGraph.Vertex
            @usableFromInline
            let width: Int
            @usableFromInline
            let height: Int
            @usableFromInline
            let directions: Directions

            @inlinable
            init(vertex: GridGraph.Vertex, width: Int, height: Int, directions: Directions) {
                self.vertex = vertex
                self.width = width
                self.height = height
                self.directions = directions
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(vertex: vertex, width: width, height: height, directions: directions) }

            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline
                let vertex: GridGraph.Vertex
                @usableFromInline
                let width: Int
                @usableFromInline
                let height: Int
                @usableFromInline
                let directions: Directions
                @usableFromInline
                var currentIndex: Int = 0

                @inlinable
                init(vertex: GridGraph.Vertex, width: Int, height: Int, directions: Directions) {
                    self.vertex = vertex
                    self.width = width
                    self.height = height
                    self.directions = directions
                    if !vertex.isInside(width: width, height: height) { currentIndex = directions.count }
                }

                @inlinable
                public mutating func next() -> GridGraph.Edge? {
                    while currentIndex < directions.count {
                        defer { currentIndex += 1 }
                        let direction = directions[directions.index(directions.startIndex, offsetBy: currentIndex)]
                        let (deltaX, deltaY) = GridGraph.delta(for: direction)
                        let previousX = vertex.x - deltaX
                        let previousY = vertex.y - deltaY
                        if previousX >= 0 && previousX < width && previousY >= 0 && previousY < height {
                            return GridGraph.Edge(source: .init(x: previousX, y: previousY), destination: vertex)
                        }
                    }
                    return nil
                }
            }
        }

        /// Visits predecessors lazily in the order of the allowed directions.
        @inlinable
        public func predecessors(of vertex: Vertex) -> some Sequence<Vertex> {
            incomingEdges(of: vertex).lazy.map(\.source)
        }

        @inlinable
        public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
            .init(vertex: vertex, width: width, height: height, directions: allowedDirections)
        }

        @inlinable
        public func inDegree(of vertex: VertexDescriptor) -> Int {
            guard vertex.isInside(width: width, height: height) else { return 0 }
            var degree = 0
            for direction in allowedDirections {
                let (deltaX, deltaY) = GridGraph.delta(for: direction)
                let previousX = vertex.x - deltaX
                let previousY = vertex.y - deltaY
                if previousX >= 0 && previousX < width && previousY >= 0 && previousY < height {
                    degree += 1
                }
            }
            return degree
        }
    }

    extension GridGraph: EdgeListGraph {
        /// The sequence of all directed edges in the grid.
        ///
        /// Checking `contains(_:)` takes O(1) time for any grid size.
        public struct Edges: Sequence, Sendable {
            @usableFromInline
            let width: Int
            @usableFromInline
            let height: Int
            @usableFromInline
            let directions: Directions

            @inlinable
            init(width: Int, height: Int, directions: Directions) {
                self.width = width
                self.height = height
                self.directions = directions
            }

            /// Checks both endpoints and at most eight directions without enumerating cells.
            @inlinable
            public func _customContainsEquatableElement(_ element: GridGraph.Edge) -> Bool? {
                let grid = GridGraph(width: width, height: height, allowedDirections: directions)
                return grid.edge(from: element.source, to: element.destination) != nil
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(width: width, height: height, directions: directions) }

            public struct Iterator: IteratorProtocol, Sendable {
                @usableFromInline
                let width: Int
                @usableFromInline
                let height: Int
                @usableFromInline
                let directions: Directions
                @usableFromInline
                var currentX: Int = 0
                @usableFromInline
                var currentY: Int
                @usableFromInline
                let endY: Int
                @usableFromInline
                var edgeIterator: GridGraph.OutgoingEdges.Iterator?

                @inlinable
                init(width: Int, height: Int, directions: Directions) {
                    self.width = width
                    self.height = height
                    self.directions = directions

                    // Every step that fits can start in row 0 or 1. Only a
                    // downward step excludes the last row as a source.
                    var first = 1
                    var end = 0
                    for direction in directions {
                        let (dx, dy) = GridGraph.delta(for: direction)
                        guard width > abs(dx), height > abs(dy) else { continue }
                        if dy >= 0 { first = 0 }
                        end = Swift.max(end, dy > 0 ? height - 1 : height)
                        if first == 0 && end == height { break }
                    }
                    currentY = first
                    endY = end
                }

                @inlinable
                public mutating func next() -> GridGraph.Edge? {
                    while true {
                        if var iterator = edgeIterator {
                            if let edge = iterator.next() {
                                edgeIterator = iterator
                                return edge
                            } else {
                                edgeIterator = nil
                            }
                        }
                        guard currentY < endY else { return nil }
                        let vertex = GridGraph.Vertex(x: currentX, y: currentY)
                        edgeIterator = GridGraph.OutgoingEdges(vertex: vertex, width: width, height: height, directions: directions).makeIterator()
                        currentX += 1
                        if currentX >= width {
                            currentX = 0
                            currentY += 1
                        }
                    }
                }
            }
        }

        /// Lists edges in row-major source order, then in the order of the allowed directions.
        /// - Complexity: O(1) per iterator step, including the first edge and the end of the sequence.
        @inlinable
        public func edges() -> Edges { .init(width: width, height: height, directions: allowedDirections) }

        /// The number of directed edges across all allowed directions.
        /// - Complexity: O(1). There are at most eight directions.
        @inlinable
        public var edgeCount: Int {
            guard width > 0, height > 0 else { return 0 }
            var count = 0
            for direction in allowedDirections {
                // A step excludes one boundary column, one boundary row, or both.
                let (dx, dy) = Self.delta(for: direction)
                count += (width - abs(dx)) * (height - abs(dy))
            }
            return count
        }
    }

    extension GridGraph: EdgeLookupGraph {
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            guard source.isInside(width: width, height: height), destination.isInside(width: width, height: height) else { return nil }
            let deltaX = destination.x - source.x
            let deltaY = destination.y - source.y
            var isAllowed = false
            for direction in allowedDirections {
                let (allowedDeltaX, allowedDeltaY) = GridGraph.delta(for: direction)
                if allowedDeltaX == deltaX && allowedDeltaY == deltaY {
                    isAllowed = true
                    break
                }
            }
            if !isAllowed { return nil }
            return Edge(source: source, destination: destination)
        }
    }

    extension GridGraph {
        /// The change of the column and the row when moving one step in a direction.
        @inlinable
        public static func delta(for direction: GridDirection) -> (Int, Int) {
            switch direction {
                case .up: return (0, -1)
                case .right: return (1, 0)
                case .down: return (0, 1)
                case .left: return (-1, 0)
                case .upRight: return (1, -1)
                case .downRight: return (1, 1)
                case .downLeft: return (-1, 1)
                case .upLeft: return (-1, -1)
            }
        }
    }

    /// Represents the possible movement directions in a grid graph.
    public enum GridDirection: CaseIterable, Hashable, Sendable {
        /// One row up.
        case up
        /// One column to the right.
        case right
        /// One row down.
        case down
        /// One column to the left.
        case left
        /// One row up and one column to the right.
        case upRight
        /// One row down and one column to the right.
        case downRight
        /// One row down and one column to the left.
        case downLeft
        /// One row up and one column to the left.
        case upLeft
    }

    extension UniqueElements<GridDirection> {
        /// Horizontal movement directions (left and right).
        public static let horizontal: Self = [.left, .right]

        /// Vertical movement directions (up and down).
        public static let vertical: Self = [.up, .down]

        /// Orthogonal movement directions (horizontal + vertical).
        public static let orthogonal: Self = horizontal + vertical

        /// Diagonal movement directions.
        public static let diagonal: Self = [.upRight, .downRight, .downLeft, .upLeft]

        /// All possible movement directions.
        public static let all: Self = orthogonal + diagonal

        static func + (lhs: Self, rhs: Self) -> Self {
            Self(lhs.orderedSet.union(rhs.orderedSet))
        }

        static func - (lhs: Self, rhs: Self) -> Self {
            Self(lhs.orderedSet.subtracting(rhs.orderedSet))
        }
    }

    extension GridGraph: Sendable {}
    extension GridGraph.Vertex: Sendable {}
    extension GridGraph.Edge: Sendable {}

#endif
