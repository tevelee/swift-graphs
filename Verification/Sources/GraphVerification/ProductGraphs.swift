import VerificationEngine
import VerificationModel

extension GraphProduct {
    var scenario: VerificationScenario {
        VerificationScenario(
            id,
            input: ProductFactors.self,
            generate: { rng in
                func factor(_ rng: inout Generator) -> [[Int]] {
                    let n = rng.draw(0 ... 4)
                    return (0 ..< n).map { _ in (0 ..< rng.draw(0 ... 4)).map { _ in rng.draw(0 ... n - 1) } }
                }
                return ProductFactors(
                    left: factor(&rng),
                    right: factor(&rng),
                    leftAccess: rng.draw(0 ... 1) == 0 ? .stored : .singlePass,
                    rightAccess: rng.draw(0 ... 1) == 0 ? .stored : .singlePass
                )
            },
            discovery: Discovery(classify: { $0.features }),
            validate: { guard $0.isValid else { throw Usage("each product factor takes up to four vertices and four declared destinations per row") } },
            check: { try check($0, $1.decode(ProductObservation.self)) },
            reduce: shrinking { $0.smaller },
            metrics: { ["left vertices": $0.left.count, "right vertices": $0.right.count] },
            present: { factors, _, root in
                Presentation(
                    summary: "Left adjacency list (\(factors.leftAccess.rawValue)) `\(factors.left)`. Right adjacency list `\(factors.right)`.",
                    details: [
                        "Right factor access: \(factors.rightAccess.rawValue). Product vertex IDs follow (left vertex, right vertex) pairs in row-major order."
                    ],
                    probe: probeCase("ProductGraphs", self.rawValue, root: root)
                )
            }
        )
    }

    /// The entry (a,b) → (c,d) in the product adjacency matrix can be derived solely from
    /// factor multiplicities. This oracle never iterates product edges or calls Graphs.
    package func check(_ factors: ProductFactors, _ actual: ProductObservation) throws {
        let pairs = factors.left.indices.flatMap { a in factors.right.indices.map { b in (a, b) } }
        let vertices = Array(pairs.indices)
        try require(actual.vertexCount == pairs.count, "product vertex count", pairs.count, actual.vertexCount)
        try require(actual.vertices == vertices, "product vertex labels", vertices, actual.vertices)
        try require(actual.rows.count == pairs.count, "product incidence row count", pairs.count, actual.rows.count)
        var outgoing = Array(repeating: [Link](), count: pairs.count)
        var incoming = outgoing
        for (u, (a, b)) in pairs.enumerated() {
            for (v, (c, d)) in pairs.enumerated() {
                let left = factors.left[a].count { $0 == c }
                let right = factors.right[b].count { $0 == d }
                let horizontal = b == d ? left : 0
                let vertical = a == c ? right : 0
                let copies =
                    switch self {
                        case .cartesian: horizontal + vertical
                        case .tensor: left * right
                        case .strong: horizontal + vertical + left * right
                        case .lexicographic: left + vertical
                    }
                let links = repeatElement(Link(u, v), count: copies)
                outgoing[u].append(contentsOf: links)
                incoming[v].append(contentsOf: links)
            }
        }
        let edges = outgoing.flatMap { $0 }
        try require(actual.edgeCount == edges.count, "product edge count", edges.count, actual.edgeCount)
        for (u, (a, b)) in pairs.enumerated() {
            let witness = ["factor vertices": json([a, b]), "product vertex": json(u)]
            let row = actual.rows[u]
            if let rereads = row.rereads {
                try require(rereads.isEmpty, "factor row reopened", [String](), rereads, witness)
            }
            try require(row.outgoing == outgoing[u], "product outgoing incidence", outgoing[u], row.outgoing, witness)
            try require(row.incoming == incoming[u], "product incoming incidence", incoming[u], row.incoming, witness)
            try require(row.outDegree == outgoing[u].count, "product out-degree", outgoing[u].count, row.outDegree, witness)
            try require(row.inDegree == incoming[u].count, "product in-degree", incoming[u].count, row.inDegree, witness)
            var hops = [Int?](repeating: nil, count: pairs.count)
            hops[u] = 0
            var frontier = [u]
            var depth = 0
            while !frontier.isEmpty {
                depth += 1
                frontier = frontier.flatMap { v in
                    outgoing[v].compactMap { edge -> Int? in
                        guard hops[edge.to] == nil else { return nil }
                        hops[edge.to] = depth
                        return edge.to
                    }
                }
            }
            try require(row.hops == hops, "product hop distances", hops, row.hops, witness)
        }
        try require(actual.edges == edges, "product edge enumeration", edges, actual.edges)
    }
}

extension ProductFactors {
    fileprivate var features: Set<String> {
        var labels: Set<String> = ["left factor: \(leftAccess.rawValue)", "right factor: \(rightAccess.rawValue)"]
        for (name, rows) in [("left", left), ("right", right)] {
            if rows.isEmpty { labels.insert("empty " + name + " factor") }
            if rows.count == 1 { labels.insert("singleton " + name + " factor") }
            if rows.contains(where: \.isEmpty) { labels.insert(name + " sink") }
            if rows.enumerated().contains(where: { $0.element.contains($0.offset) }) { labels.insert(name + " loop") }
            if rows.contains(where: { Set($0).count < $0.count }) { labels.insert(name + " parallel edges") }
        }
        if left.count != right.count { labels.insert("unequal factor sizes") }
        return labels
    }

    fileprivate var smaller: [Self] {
        func reductions(_ rows: [[Int]]) -> [[[Int]]] {
            var candidates = rows.indices.map { removed in
                rows.indices.filter { $0 != removed }.map { u in
                    rows[u].filter { $0 != removed }.map { $0 > removed ? $0 - 1 : $0 }
                }
            }
            for (u, targets) in rows.enumerated() {
                for i in targets.indices {
                    var copy = rows
                    copy[u].remove(at: i)
                    candidates.append(copy)
                }
            }
            return candidates
        }
        return reductions(left).map { Self(left: $0, right: right, leftAccess: leftAccess, rightAccess: rightAccess) }
            + reductions(right).map { Self(left: left, right: $0, leftAccess: leftAccess, rightAccess: rightAccess) }
    }
}
