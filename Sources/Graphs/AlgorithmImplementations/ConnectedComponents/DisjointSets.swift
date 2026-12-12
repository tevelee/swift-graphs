#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY || GRAPHS_OPTIMIZATION
    /// A partition of vertices that can be joined incrementally by undirected edges.
    /// Union by size and path compression give amortized near-constant-time connectivity queries.
    public struct DisjointSets<Vertex: Hashable> {
        @usableFromInline var vertices: [Vertex] = []
        @usableFromInline var indices: [Vertex: Int] = [:]
        /// Roots store the negative size of their component. Other entries store a parent index.
        @usableFromInline var parents: [Int] = []
        @usableFromInline var numberOfComponents = 0

        @inlinable public init() {}

        /// Inserts each distinct vertex as an isolated component.
        @inlinable public init(_ vertices: some Sequence<Vertex>) {
            let capacity = vertices.underestimatedCount
            self.vertices.reserveCapacity(capacity)
            indices.reserveCapacity(capacity)
            parents.reserveCapacity(capacity)
            for vertex in vertices { insert(vertex) }
        }

        @inlinable public var componentCount: Int { numberOfComponents }

        /// Sizes of the current components, in unspecified order.
        @inlinable public var componentSizes: [Int] {
            parents.compactMap { $0 < 0 ? -$0 : nil }
        }

        /// Inserts a singleton. An existing vertex keeps its component.
        @inlinable @discardableResult
        public mutating func insert(_ vertex: Vertex) -> Bool {
            guard indices[vertex] == nil else { return false }
            indices[vertex] = vertices.count
            vertices.append(vertex)
            parents.append(-1)
            numberOfComponents += 1
            return true
        }

        /// Joins two registered vertices. Returns true exactly when two components merge.
        @inlinable @discardableResult
        public mutating func union(_ first: Vertex, _ second: Vertex) -> Bool {
            guard let a = indices[first], let b = indices[second] else { return false }
            let firstRoot = root(of: a)
            let secondRoot = root(of: b)
            guard firstRoot != secondRoot else { return false }
            joinRoots(firstRoot, secondRoot)
            return true
        }

        /// Returns false if either vertex has not been inserted.
        @inlinable public mutating func areConnected(_ first: Vertex, _ second: Vertex) -> Bool {
            guard let a = indices[first], let b = indices[second] else { return false }
            return root(of: a) == root(of: b)
        }

        /// The sets, each in vertex order, listed by their first vertex. Dictionary order would follow storage
        /// addresses and change from call to call.
        @inlinable mutating func groupedVertices() -> [[Vertex]] {
            var position: [Int: Int] = [:]
            var groups: [[Vertex]] = []
            for index in vertices.indices {
                let component = root(of: index)
                if let existing = position[component] {
                    groups[existing].append(vertices[index])
                } else {
                    position[component] = groups.count
                    groups.append([vertices[index]])
                }
            }
            return groups
        }

        @inlinable
        mutating func root(of vertex: Int) -> Int {
            var index = vertex
            while parents[index] >= 0 {
                let parent = parents[index]
                if parents[parent] < 0 { return parent }
                parents[index] = parents[parent]
                index = parents[index]
            }
            return index
        }

        /// Joins two distinct roots previously returned by this partition.
        @inlinable
        mutating func joinRoots(_ first: Int, _ second: Int) {
            let (larger, smaller) = parents[first] <= parents[second] ? (first, second) : (second, first)
            parents[larger] += parents[smaller]
            parents[smaller] = larger
            numberOfComponents -= 1
        }
    }

    extension DisjointSets: Sendable where Vertex: Sendable {}
#endif
