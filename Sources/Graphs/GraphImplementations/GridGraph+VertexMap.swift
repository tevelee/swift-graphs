#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph {
        /// A property map with one value per grid cell, stored in row-major order.
        public struct VertexMap<Value>: MutablePropertyMap {
            @usableFromInline let width: Int
            @usableFromInline var cells: [Value]

            @inlinable init(grid: GridGraph, repeating value: Value) {
                width = grid.width
                cells = Array(repeating: value, count: grid.vertexCount)
            }

            /// All cell values in row-major order, including cells hidden by a graph view.
            ///
            /// The value at `(x, y)` occupies slot `y * width + x`. Later writes to the
            /// map leave the array unchanged.
            /// - Complexity: O(1). The array shares storage until a write requires a copy.
            @inlinable public var values: [Value] { cells }

            /// Replaces every cell, including cells hidden by a graph view.
            /// - Complexity: O(n) for n stored values.
            @inlinable
            public mutating func fill(with value: Value) {
                for index in cells.indices { cells[index] = value }
            }

            #if compiler(>=6.2)
                /// Accesses a vertex within the grid's bounds.
                @inlinable public subscript(vertex: Vertex) -> Value {
                    set { cells[index(of: vertex)] = newValue }
                    _read { yield cells[index(of: vertex)] }
                    _modify { yield &cells[index(of: vertex)] }
                }
            #else
                /// Accesses a vertex within the grid's bounds.
                @inlinable public subscript(vertex: Vertex) -> Value {
                    get { cells[index(of: vertex)] }
                    set { cells[index(of: vertex)] = newValue }
                }
            #endif

            @inlinable func index(of vertex: Vertex) -> Int {
                precondition((0 ..< width).contains(vertex.x))
                return vertex.y * width + vertex.x
            }
        }

        /// Creates a vertex property map with the same dimensions as this grid.
        @inlinable public func vertexMap<Value>(repeating value: Value) -> VertexMap<Value> {
            VertexMap(grid: self, repeating: value)
        }
    }

    extension GridGraph.VertexMap: Sendable where Value: Sendable {}
#endif
