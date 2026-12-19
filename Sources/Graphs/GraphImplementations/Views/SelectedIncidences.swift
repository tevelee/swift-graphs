extension UndirectedIncidenceGraph {
    // Checking symmetry alone needs only the outstanding balance per identity.
    func hasCompletePairs(in scan: ((EdgeDescriptor) -> Void) -> Bool) -> Bool {
        scanPairs(in: scan)
    }

    // One split makes every visible incidence directed. Keep both possible
    // listings until the scan finishes so no row needs to be reopened.
    func projectEdges(in scan: ((EdgeDescriptor) -> Void) -> Bool) -> [EdgeDescriptor] {
        var all: [EdgeDescriptor] = []
        var representatives: [EdgeDescriptor] = []
        let symmetric = scanPairs(in: scan) { edge, first in
            all.append(edge)
            if first { representatives.append(edge) }
        }
        guard !hasRunOut else { return [] }
        return symmetric ? representatives : all
    }

    private func scanPairs(in scan: ((EdgeDescriptor) -> Void) -> Bool, visit: ((EdgeDescriptor, Bool) -> Void)? = nil) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        var pairs = IncidencePairs<EdgeDescriptor, EdgeIdentity>()
        let listed = scan { edge in
            let identity = edgeIdentity(of: edge)
            guard !cancellation.hasRunOut else { return }
            let first = pairs.insert(edge, identity: identity)
            visit?(edge, first)
        }
        return listed && !cancellation.hasRunOut && pairs.complete
    }
}

// These views enumerate edges in the original selection's vertex and row order.
// An independent edge list or a reversed view may have a different order.
protocol SelectedRowListing: IncidenceGraph where VertexDescriptor: Hashable {}

extension InducedSubgraph: SelectedRowListing {}
extension MemoizedGraph: SelectedRowListing where Base: SelectedRowListing {}
extension ComputedEdgePropertyGraph: SelectedRowListing where Base: SelectedRowListing {}
extension ComputedVertexPropertyGraph: SelectedRowListing where Base: SelectedRowListing {}
extension CancellableGraphView: SelectedRowListing where Base: SelectedRowListing {}
extension BipartiteGraphView: SelectedRowListing where Base: SelectedRowListing {}
extension IncomingEdgeIndex: SelectedRowListing where Base: SelectedRowListing {}

extension FilteredGraphView where Base: UndirectedIncidenceGraph {
    // Explicit pairs already provide a representative and its exact opposite.
    var usesSelectedRows: Bool { base is any SelectedRowListing && !(base is any PairedEdgeList) }
}
