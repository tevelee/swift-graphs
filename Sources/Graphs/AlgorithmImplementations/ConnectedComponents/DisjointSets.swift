#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY || GRAPHS_OPTIMIZATION
    /// A partition of vertices that can be joined incrementally by undirected edges.
    /// Union by size and path compression give amortized near-constant-time connectivity queries.
    public struct DisjointSets<Vertex: Hashable> {
        @usableFromInline var vertices: [Vertex] = []
        @usableFromInline var indices: [Vertex: Int] = [:]
        @usableFromInline var forest = DisjointSetForest()

        /// Creates an empty partition.
        @inlinable public init() {}

        /// Inserts each distinct vertex as an isolated component.
        @inlinable public init(_ vertices: some Sequence<Vertex>) {
            let capacity = vertices.underestimatedCount
            self.vertices.reserveCapacity(capacity)
            indices.reserveCapacity(capacity)
            func register(_ index: inout Int?, at position: Int) -> Bool {
                guard index == nil else { return false }
                index = position
                return true
            }
            // Graph listings normally contain distinct vertices. Register them in one
            // lookup each and initialize the singleton forest in one allocation.
            var iterator = vertices.makeIterator()
            while let vertex = iterator.next() {
                guard register(&indices[vertex], at: self.vertices.count) else {
                    // For repeated inputs, insert can skip mutation on a duplicate.
                    forest = DisjointSetForest(count: self.vertices.count)
                    forest.parents.reserveCapacity(capacity)
                    while let remaining = iterator.next() { insert(remaining) }
                    return
                }
                self.vertices.append(vertex)
            }
            forest = DisjointSetForest(count: self.vertices.count)
        }

        /// The number of current components.
        @inlinable public var componentCount: Int { forest.numberOfComponents }

        /// Sizes of the current components, in unspecified order.
        @inlinable public var componentSizes: [Int] {
            forest.parents.compactMap { $0 < 0 ? -$0 : nil }
        }

        /// Returns the number of vertices connected to this vertex, including itself.
        /// Returns `nil` for an unregistered vertex and 1 for an isolated vertex.
        ///
        /// Like `areConnected(_:_:)`, this compresses paths while finding the component.
        /// - Complexity: Expected amortized O(α(V)) time for V registered vertices.
        @inlinable public mutating func componentSize(containing vertex: Vertex) -> Int? {
            guard let index = indices[vertex] else { return nil }
            let root = forest.root(of: index)
            return -forest.parents[root]
        }

        /// Captures the current components, including isolated vertices.
        ///
        /// Groups follow the first inserted member of each component. Members keep
        /// insertion order. Later insertions and unions leave the snapshot unchanged.
        /// Group indices can change between snapshots.
        /// - Complexity: O(V α(V)) time and O(V) space for V registered vertices.
        @inlinable public func partition() -> VertexPartition<Vertex> {
            VertexPartition(snapshotOf: self)
        }

        /// Inserts a singleton. An existing vertex keeps its component.
        @inlinable @discardableResult
        public mutating func insert(_ vertex: Vertex) -> Bool {
            guard indices[vertex] == nil else { return false }
            indices[vertex] = vertices.count
            vertices.append(vertex)
            forest.parents.append(-1)
            forest.numberOfComponents += 1
            return true
        }

        /// Joins two registered vertices. Returns true exactly when two components merge.
        @inlinable @discardableResult
        public mutating func union(_ first: Vertex, _ second: Vertex) -> Bool {
            guard let a = indices[first], let b = indices[second] else { return false }
            return forest.join(a, b)
        }

        /// Returns false if either vertex has not been inserted.
        @inlinable public mutating func areConnected(_ first: Vertex, _ second: Vertex) -> Bool {
            guard let a = indices[first], let b = indices[second] else { return false }
            return forest.root(of: a) == forest.root(of: b)
        }

        /// Assign consecutive labels in order of first appearance, independently of union order.
        @inlinable mutating func forEachLabel(_ visit: (Vertex, Int) -> Bool) {
            var position = [Int](repeating: -1, count: vertices.count)
            var count = 0
            for index in vertices.indices {
                let root = forest.root(of: index)
                if position[root] == -1 {
                    position[root] = count
                    count += 1
                }
                if !visit(vertices[index], position[root]) { break }
            }
        }

        @inlinable mutating func groupedVertices() -> [[Vertex]] {
            var groups = Array(repeating: [Vertex](), count: componentCount)
            forEachLabel { vertex, label in
                groups[label].append(vertex)
                return true
            }
            return groups
        }
    }

    extension DisjointSets: Sendable where Vertex: Sendable {}

    extension VertexPartition {
        @inlinable
        init(snapshotOf sets: DisjointSets<Vertex>) {
            // Compress paths in a local copy. The registered indices already identify
            // every vertex, so only the dictionary values need to change.
            var copy = sets
            var groups = Array(repeating: [Vertex](), count: sets.componentCount)
            var labels: [Int] = []
            labels.reserveCapacity(sets.vertices.count)
            copy.forEachLabel { vertex, label in
                groups[label].append(vertex)
                labels.append(label)
                return true
            }
            self.groups = groups
            vertexToGroup = sets.indices.mapValues { labels[$0] }
        }
    }
#endif

/// Index-based union-find is also needed by cycle detection with all traits disabled.
@usableFromInline
struct DisjointSetForest: Sendable {
    /// Roots store the negative size of their component. Other entries store a parent index.
    @usableFromInline var parents: [Int]
    @usableFromInline var numberOfComponents: Int

    @inlinable
    init(count: Int = 0) {
        parents = Array(repeating: -1, count: count)
        numberOfComponents = count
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

    @inlinable @discardableResult
    mutating func join(_ first: Int, _ second: Int) -> Bool {
        let a = root(of: first)
        let b = root(of: second)
        guard a != b else { return false }
        joinRoots(a, b)
        return true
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
