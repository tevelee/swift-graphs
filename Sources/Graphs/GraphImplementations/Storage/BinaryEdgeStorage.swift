#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import OrderedCollections

    /// A storage implementation for binary tree edge structures.
    ///
    /// BinaryEdgeStore provides efficient storage for binary tree graphs where each vertex
    /// can have at most two children (left and right). This is optimized for binary tree
    /// algorithms and provides O(1) access to left and right edges.
    public struct BinaryEdgeStore<Vertex: Hashable> {
        /// Creates an empty store with independent left and right child positions.
        @inlinable
        public init() {}

        /// An edge descriptor for binary tree edges.
        public struct Edge: Identifiable, Hashable {
            public let id: Int

            /// Creates a descriptor for the edge with this number. Use the descriptors that the storage returns instead.
            @inlinable
            public init(id: Int) {
                self.id = id
            }

            @inlinable
            public func _rawHashValue(seed: Int) -> Int { descriptorHash(id, seed: seed) }
        }

        @usableFromInline
        var leftEdgeMap: [Vertex: Edge] = [:]
        @usableFromInline
        var rightEdgeMap: [Vertex: Edge] = [:]
        @usableFromInline
        var edgesStore: OrderedDictionary<Edge, (source: Vertex, destination: Vertex)> = [:]
        @usableFromInline
        var nextEdgeId: Int = 0
    }

    extension BinaryEdgeStore: EdgeStorage {
        /// Every live edge, in insertion order.
        @inlinable
        public func edges() -> UniqueElements<Edge> { UniqueElements(edgesStore.keys) }

        /// The number of live edges.
        @inlinable
        public var edgeCount: Int { edgesStore.count }

        /// The vertices that the edge joins, or `nil` if no live edge has this descriptor.
        @inlinable
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            edgesStore[edge]
        }

        /// The edges to the children of a vertex, the left one first.
        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> [Edge] {
            var result: [Edge] = []
            if let e = leftEdgeMap[vertex] { result.append(e) }
            if let e = rightEdgeMap[vertex] { result.append(e) }
            return result
        }

        /// The number of children of a vertex.
        @inlinable
        public func outDegree(of vertex: Vertex) -> Int {
            (leftEdgeMap[vertex] != nil ? 1 : 0) + (rightEdgeMap[vertex] != nil ? 1 : 0)
        }

        /// The edges from the parents of a vertex. This checks every edge.
        @inlinable
        public func incomingEdges(of vertex: Vertex) -> [Edge] {
            var result: [Edge] = []
            for (edge, endpoints) in edgesStore where endpoints.destination == vertex {
                result.append(edge)
            }
            return result
        }

        /// The number of parents of a vertex. This checks every edge.
        @inlinable
        public func inDegree(of vertex: Vertex) -> Int {
            var count = 0
            for endpoints in edgesStore.values where endpoints.destination == vertex {
                count += 1
            }
            return count
        }

        /// Adds a child to the left position if it is empty, or else to the right one, replacing the edge there.
        @discardableResult
        @inlinable
        public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
            addEdgeWithChanges(from: source, to: destination).edge
        }

        /// Fills the left slot first, then the right slot, replacing an existing right child.
        @inlinable
        public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
            insertChild(of: source, at: leftEdgeMap[source] == nil ? .left : .right, to: destination)
        }

        @inlinable
        mutating func insertChild(of parent: Vertex, at position: BinaryChildPosition, to child: Vertex) -> EdgeInsertion<Vertex, Edge> {
            let edge = Edge(id: nextEdgeId)
            nextEdgeId &+= 1
            let previous: Edge?
            switch position {
                case .left: previous = leftEdgeMap.updateValue(edge, forKey: parent)
                case .right: previous = rightEdgeMap.updateValue(edge, forKey: parent)
            }
            edgesStore[edge] = (parent, child)
            guard let previous, let endpoints = edgesStore.removeValue(forKey: previous) else { return EdgeInsertion(edge: edge) }
            return EdgeInsertion(edge: edge, removedEdges: [(previous, endpoints.source, endpoints.destination)])
        }

        #if swift(>=6.2)
            /// Removes an edge. Nothing changes if no live edge has this descriptor.
            @inlinable
            public mutating func remove(edge: consuming Edge) {
                _ = removeEdgeWithEndpoints(edge)
            }
        #else
            /// Removes an edge. Nothing changes if no live edge has this descriptor.
            @inlinable
            public mutating func remove(edge: Edge) {
                _ = removeEdgeWithEndpoints(edge)
            }
        #endif

        /// Removes a child edge and returns its former endpoints.
        @inlinable
        public mutating func removeEdgeWithEndpoints(_ edge: Edge) -> (source: Vertex, destination: Vertex)? {
            guard let endpoints = edgesStore.removeValue(forKey: edge) else { return nil }
            let parent = endpoints.source
            if leftEdgeMap[parent] == edge {
                leftEdgeMap.removeValue(forKey: parent)
            }
            if rightEdgeMap[parent] == edge {
                rightEdgeMap.removeValue(forKey: parent)
            }
            return endpoints
        }
    }

    extension BinaryEdgeStore: BinaryEdgeStorage {
        /// Installs a child without touching the opposite position, even when it is empty.
        @inlinable
        public mutating func setChild(of parent: Vertex, at position: BinaryChildPosition, to child: Vertex) -> EdgeInsertion<Vertex, Edge>? {
            insertChild(of: parent, at: position, to: child)
        }

        /// The edge to the left child, or `nil` if that position is empty.
        @inlinable
        public func leftEdge(of v: Vertex) -> Edge? {
            leftEdgeMap[v]
        }

        /// The edge to the right child, or `nil` if that position is empty.
        @inlinable
        public func rightEdge(of v: Vertex) -> Edge? {
            rightEdgeMap[v]
        }
    }

    extension BinaryEdgeStore: Sendable where Vertex: Sendable {}
    extension BinaryEdgeStore.Edge: Sendable {}

#endif
