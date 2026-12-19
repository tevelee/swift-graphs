extension IncidenceGraph where Self: EdgeListGraph, VertexDescriptor: Hashable {
    /// Checks if the graph is a tree using the specified algorithm.
    ///
    /// - Parameter algorithm: The tree property algorithm to use
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    public func isTree(
        using algorithm: some TreePropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.isTree(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
    /// Checks for an undirected tree or a directed tree pointing away from its unique root.
    /// The empty graph is also accepted.
    ///
    /// When an induced subgraph lists edges through its outgoing rows, the
    /// built-in checks reuse those rows for traversal, even on single-pass inputs.
    ///
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    public func isTree() -> Bool {
        isTree(using: .dfs())
    }
}

/// A protocol for tree property algorithms.
public protocol TreePropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & EdgeListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph is a tree.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    func isTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

extension ObservedAlgorithm: TreePropertyAlgorithm where Base: TreePropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func isTree(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.isTree(in: graph, observation: combined) }
    }
}

extension TreePropertyAlgorithm {
    /// Checks whether a graph is a tree without observing algorithm events.
    @inlinable
    public func isTree(in graph: Graph) -> Bool {
        isTree(in: graph, observation: nil)
    }
}

extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
    @usableFromInline
    var treeSelection: MemoizedGraph<Self>? {
        self is any SelectedRowListing ? memoized() : nil
    }

    /// Preserve the inputs needed to find the root. Graphs with independent counts
    /// can reject an edge count mismatch without opening either listing.
    @inlinable
    func checkTree(
        observing: Bool,
        checked: (Int, Int) -> Void,
        mismatch: (Int, Int) -> Void,
        fromRoot: (VertexDescriptor, Int, MemoizedGraph<Self>?) -> Bool
    ) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        let selection = treeSelection
        // A filter inspecting opposite incidences saves the listing it walks.
        // Let it do that before counting vertices consumes a single-pass source.
        lazy var undirected = selection?.isUndirected ?? isUndirected
        if !(Self.self is any IndependentListCounts.Type) {
            _ = undirected
            guard !cancellation.hasRunOut else { return false }
        }
        let (listing, count) = countedVertices()
        guard !cancellation.hasRunOut else { return false }
        guard count > 0 else { return true }

        let expected = count - 1
        // A stored count mismatch needs no incidence or orientation lookup.
        let actual: Int
        let buffered: [EdgeDescriptor]?
        if listing == nil || undirected {
            guard !cancellation.hasRunOut else { return false }
            actual = selection?.edgeCount ?? edgeCount
            buffered = nil
        } else {
            guard !cancellation.hasRunOut else { return false }
            // Only a matching count needs replay. An observer still needs the exact
            // size of an oversized input, but no more descriptors need to be kept.
            var saved: [EdgeDescriptor] = []
            var seen = 0
            for edge in selection?.edges() ?? edges() {
                guard !cancellation.hasRunOut else { return false }
                seen += 1
                if seen <= expected {
                    saved.append(edge)
                } else if !observing {
                    return false
                }
            }
            actual = seen
            buffered = saved
        }
        guard !cancellation.hasRunOut else { return false }
        checked(expected, actual)
        guard !cancellation.hasRunOut else { return false }
        guard actual == expected else {
            mismatch(expected, actual)
            return false
        }

        // Every non-root of a directed tree needs a distinct incoming edge.
        var children: Set<VertexDescriptor> = []
        if !undirected {
            func collect<S: Sequence>(_ input: S) -> Bool where S.Element == EdgeDescriptor {
                for edge in input {
                    guard !cancellation.hasRunOut, let child = destination(of: edge),
                        !cancellation.hasRunOut, children.insert(child).inserted
                    else { return false }
                }
                return !cancellation.hasRunOut
            }
            guard buffered.map(collect) ?? collect(edges()) else { return false }
        }
        func findRoot<S: Sequence>(_ input: S) -> VertexDescriptor? where S.Element == VertexDescriptor {
            for vertex in input {
                guard !cancellation.hasRunOut else { return nil }
                if !children.contains(vertex) { return vertex }
            }
            return nil
        }
        guard let root = listing.map(findRoot) ?? findRoot(vertices()) else { return false }
        return fromRoot(root, count, selection)
    }
}
