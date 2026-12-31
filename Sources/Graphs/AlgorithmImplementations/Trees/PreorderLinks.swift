// The link positions are relative to the topological order, including for
// subtrees that start partway through a shared preorder.
private protocol PreorderLinks: RootedForest {
    func forEachLink(startingAt offset: Int, _ visit: (Int, Int, EdgeDescriptor) -> Void)
}

extension IndexedRootedTree: PreorderLinks {
    fileprivate func forEachLink(startingAt offset: Int, _ visit: (Int, Int, EdgeDescriptor) -> Void) {
        let shift = offset - bounds.lowerBound
        let cancellation = GraphCancellation(Self.self)
        for parent in bounds {
            guard !cancellation.hasRunOut else { return }
            var child = parent + 1
            for edge in storage.nodes[parent].children {
                guard !cancellation.hasRunOut else { return }
                visit(parent + shift, child + shift, edge)
                // Skip this child's descendants to preserve outgoing edge order.
                child = storage.nodes[child].end
            }
        }
    }
}

extension ForestIndex: PreorderLinks where Component == IndexedRootedTree<Base> {
    fileprivate func forEachLink(startingAt offset: Int, _ visit: (Int, Int, EdgeDescriptor) -> Void) {
        var next = offset
        for tree in trees {
            guard !hasRunOut else { return }
            tree.forEachLink(startingAt: next, visit)
            next += tree.bounds.count
        }
    }
}

@usableFromInline
typealias PreorderLinkScan<Edge> = (Int, (Int, Int, Edge) -> Void) -> Void

extension RootedForest {
    // Open the indexed representation once. Generic forest callers get the
    // same traversal without adding a requirement to RootedForest.
    @usableFromInline
    var preorderLinks: PreorderLinkScan<EdgeDescriptor>? {
        func scan<T: PreorderLinks>(_ tree: T) -> PreorderLinkScan<EdgeDescriptor>? {
            tree.forEachLink(startingAt:_:) as? PreorderLinkScan<EdgeDescriptor>
        }
        guard let indexed = self as? any PreorderLinks else { return nil }
        return scan(indexed)
    }
}
