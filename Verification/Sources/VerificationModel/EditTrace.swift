package enum EditBackend: String, CaseIterable {
    case list, matrix, csr, coo
    package var id: String { "edits/" + rawValue }
}

/// Labels refer to live vertices. A later insertion may reuse a deleted label.
package enum Edit: Codable, Equatable {
    case insert(vertex: Int)
    case remove(vertex: Int)
    case connect(from: Int, to: Int)
    case disconnect(from: Int, to: Int)
}

package struct Link: Hashable, Codable, Comparable {
    package let from, to: Int

    package init(_ from: Int, _ to: Int) {
        self.from = from
        self.to = to
    }

    package static func < (lhs: Self, rhs: Self) -> Bool { (lhs.from, lhs.to) < (rhs.from, rhs.to) }
}

package struct EditSnapshot: Codable {
    package struct Vertex: Codable, Equatable {
        package let label, incoming, outgoing: Int
        /// Distance from the smallest live label.
        package let hops: Int?

        package init(label: Int, incoming: Int, outgoing: Int, hops: Int?) {
            self.label = label
            self.incoming = incoming
            self.outgoing = outgoing
            self.hops = hops
        }
    }

    package let vertices: [Vertex]
    package let links: [Link]
    /// One-based insertion steps whose property values are still alive.
    package let vertexProperties, edgeProperties: [Int]

    package init(vertices: [Vertex], links: [Link], vertexProperties: [Int], edgeProperties: [Int]) {
        self.vertices = vertices.sorted { $0.label < $1.label }
        self.links = links.sorted()
        self.vertexProperties = vertexProperties.sorted()
        self.edgeProperties = edgeProperties.sorted()
    }
}
