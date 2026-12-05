#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph {
        /// A property map with one value per grid cell, stored in row-major order.
        public struct VertexMap<Value>: MutablePropertyMap {
            @usableFromInline let width: Int
            @usableFromInline var cells: [Value]

            @inlinable init(width: Int, height: Int, repeating value: Value) {
                self.width = width
                cells = Array(repeating: value, count: width * height)
            }

            /// Accesses a vertex within the grid's bounds.
            @inlinable public subscript(vertex: Vertex) -> Value {
                get { cells[index(of: vertex)] }
                set { cells[index(of: vertex)] = newValue }
            }

            @inlinable func index(of vertex: Vertex) -> Int {
                precondition((0 ..< width).contains(vertex.x))
                return vertex.y * width + vertex.x
            }
        }

        /// Creates a vertex property map with the same dimensions as this grid.
        @inlinable public func vertexMap<Value>(repeating value: Value) -> VertexMap<Value> {
            VertexMap(width: width, height: height, repeating: value)
        }
    }

    extension GridGraph.VertexMap: Sendable where Value: Sendable {}
#endif
