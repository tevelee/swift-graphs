package enum GraphFamily: String, Codable, CaseIterable {
    case path, cycle, star, wheel, ladder, complete, completeBipartite, hypercube, petersen
}

package struct FamilyQuery: Codable {
    package static let id = "families/incidence"
    package let family: GraphFamily
    package let size: Int
    package let right: Int?
    package let vertex: Int

    package init(_ family: GraphFamily, size: Int, right: Int? = nil, vertex: Int) {
        self.family = family
        self.size = size
        self.right = right
        self.vertex = vertex
    }
}

package struct FamilyObservation: Codable {
    package let vertices: [Int]
    package let edges: [Link]
    package let incoming, outgoing, adjacent, lookup: [Int]
    package let inDegree, outDegree: Int
    package let hops: [Int: Int]?

    package init(
        vertices: [Int],
        edges: [Link],
        incoming: [Int],
        outgoing: [Int],
        adjacent: [Int],
        lookup: [Int],
        inDegree: Int,
        outDegree: Int,
        hops: [Int: Int]?
    ) {
        self.vertices = vertices
        self.edges = edges
        self.incoming = incoming.sorted()
        self.outgoing = outgoing.sorted()
        self.adjacent = adjacent.sorted()
        self.lookup = lookup.sorted()
        self.inDegree = inDegree
        self.outDegree = outDegree
        self.hops = hops
    }
}
