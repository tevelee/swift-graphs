package enum GraphProduct: String, CaseIterable {
    case cartesian, tensor, strong, lexicographic
    package var id: String { "products/" + rawValue }
}

/// Each factor is an adjacency list. The array index is the vertex ID and repeated destinations are parallel edges.
package struct ProductFactors: Codable {
    package enum Access: String, Codable, CaseIterable { case singlePass, stored }

    package let left, right: [[Int]]
    package let leftAccess, rightAccess: Access

    package init(left: [[Int]], right: [[Int]], leftAccess: Access = .stored, rightAccess: Access = .singlePass) {
        self.left = left
        self.right = right
        self.leftAccess = leftAccess
        self.rightAccess = rightAccess
    }

    private enum CodingKeys: String, CodingKey { case left, right, leftAccess, rightAccess }

    package init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        left = try fields.decode([[Int]].self, forKey: .left)
        right = try fields.decode([[Int]].self, forKey: .right)
        leftAccess = try fields.decodeIfPresent(Access.self, forKey: .leftAccess) ?? .stored
        rightAccess = try fields.decodeIfPresent(Access.self, forKey: .rightAccess) ?? .singlePass
    }

    package var isValid: Bool {
        [left, right].allSatisfy { rows in
            rows.count <= 4 && rows.allSatisfy { $0.count <= 4 && $0.allSatisfy(rows.indices.contains) }
        }
    }
}

package struct ProductObservation: Codable {
    package struct Row: Codable {
        package let outgoing, incoming: [Link]
        package let outDegree, inDegree: Int
        package let hops: [Int?]
        package let rereads: [String]?

        package init(outgoing: [Link], incoming: [Link], outDegree: Int, inDegree: Int, hops: [Int?], rereads: [String]) {
            self.outgoing = outgoing.sorted()
            self.incoming = incoming.sorted()
            self.outDegree = outDegree
            self.inDegree = inDegree
            self.hops = hops
            self.rereads = rereads.isEmpty ? nil : rereads
        }
    }

    package let vertexCount, edgeCount: Int
    package let vertices: [Int]
    package let edges: [Link]
    package let rows: [Row]

    package init(vertexCount: Int, edgeCount: Int, vertices: [Int], edges: [Link], rows: [Row]) {
        self.vertexCount = vertexCount
        self.edgeCount = edgeCount
        self.vertices = vertices.sorted()
        self.edges = edges.sorted()
        self.rows = rows
    }
}
