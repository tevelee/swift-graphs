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
