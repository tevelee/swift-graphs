import VerificationEngine
import VerificationModel

extension GraphFamily {
    package var sizes: ClosedRange<Int> {
        switch self {
            case .petersen: 10 ... 10
            case .hypercube: 0 ... 5
            case .wheel: 3 ... 8
            case .cycle, .ladder: 1 ... 8
            default: 0 ... 8
        }
    }

    package func vertexCount(size: Int, right: Int?) -> Int {
        switch self {
            case .star, .wheel: size + 1
            case .ladder: 2 * size
            case .completeBipartite: size + (right ?? 0)
            case .hypercube: 1 << size
            default: size
        }
    }
}

extension FamilyQuery {
    private var count: Int { family.vertexCount(size: size, right: right) }

    private static func generate(_ rng: inout Generator) -> Self {
        let families = GraphFamily.allCases
        let family = families[rng.draw(0 ... families.count - 1)]
        let size = rng.draw(family.sizes)
        let right = family == .completeBipartite ? rng.draw(0 ... 8) : nil
        let count = family.vertexCount(size: size, right: right)
        let vertex =
            switch rng.draw(0 ... 3) {
                case 0: -1
                case 1: count
                default: rng.draw(0 ... max(0, count - 1))
            }
        return Self(family, size: size, right: right, vertex: vertex)
    }

    private func validate() throws {
        guard family.sizes.contains(size), (family == .completeBipartite) == (right != nil),
            (0 ... 8).contains(right ?? 0), (-1 ... count).contains(vertex)
        else { throw Usage("invalid graph family size or query vertex") }
    }

    private var features: Set<String> {
        var labels: Set<String> = [family.rawValue]
        if count == 0 { labels.insert("empty graph") }
        if size == family.sizes.lowerBound { labels.insert("smallest size") }
        if vertex == -1 {
            labels.insert("below lower bound")
        } else if vertex == count {
            labels.insert("above upper bound")
        } else {
            labels.insert("member vertex")
        }
        return labels
    }

    private var smaller: [Self] {
        func resized(_ size: Int, _ right: Int?) -> Self {
            let newCount = family.vertexCount(size: size, right: right)
            return Self(family, size: size, right: right, vertex: min(vertex, newCount))
        }
        var queries = (family.sizes.lowerBound ..< size).map { resized($0, right) }
        if let right { queries += (0 ..< right).map { resized(size, $0) } }
        if vertex > 0 { queries += (0 ..< vertex).map { Self(family, size: size, right: right, vertex: $0) } }
        return queries
    }

    /// Materialize the global edge sequence, then derive each query from that relation.
    package func check(_ actual: FamilyObservation) throws {
        let vertices = Array(0 ..< count)
        let name = family.rawValue
        let witness = ["vertex": json(vertex)]
        try require(actual.vertices.sorted() == vertices, name + " vertex domain", vertices, actual.vertices)
        let invalid = actual.edges.filter { !vertices.contains($0.from) || !vertices.contains($0.to) }
        try require(invalid.isEmpty, name + " edges have known endpoints", [Link](), invalid)
        let outgoing = actual.edges.filter { $0.from == vertex }.map(\.to).sorted()
        let incoming = actual.edges.filter { $0.to == vertex }.map(\.from).sorted()
        try require(actual.outgoing == outgoing, name + " outgoing incidence", outgoing, actual.outgoing, witness)
        try require(actual.incoming == incoming, name + " incoming incidence", incoming, actual.incoming, witness)
        try require(actual.adjacent == outgoing, name + " adjacency", outgoing, actual.adjacent, witness)
        try require(actual.lookup == outgoing, name + " edge lookup", outgoing, actual.lookup, witness)
        try require(actual.outDegree == outgoing.count, name + " out-degree", outgoing.count, actual.outDegree, witness)
        try require(actual.inDegree == incoming.count, name + " in-degree", incoming.count, actual.inDegree, witness)
        if vertices.contains(vertex) {
            let arcs = actual.edges.map { Arc(source: $0.from, target: $0.to, weight: 1, capacity: 1) }
            let graph = Input(count: count, edges: arcs, order: vertices, source: vertex, target: nil, parameter: 0)
            let expected = graph.levels(from: vertex)
            try require(actual.hops == expected, name + " hop distances", expected, actual.hops, witness)
        }
    }

    static var scenario: VerificationScenario {
        VerificationScenario(
            id,
            input: Self.self,
            generate: generate,
            discovery: Discovery(classify: { $0.features }),
            validate: { try $0.validate() },
            check: { try $0.check($1.decode(FamilyObservation.self)) },
            reduce: shrinking { $0.smaller },
            metrics: { ["vertices": $0.count] },
            present: { query, _, root in
                let sizes = [query.size, query.right].compactMap { $0 }.map(String.init).joined(separator: ", ")
                return Presentation(
                    summary: "\(query.family.rawValue)(\(sizes)) with \(query.count) vertices",
                    query: "Incidences at vertex \(query.vertex)",
                    probe: probeCase("FamilyQuery", query.family.rawValue, root: root)
                )
            }
        )
    }
}
