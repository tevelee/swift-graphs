import VerificationEngine
import VerificationModel

/// A flat directed relation. Each value is the step that introduced the element.
private struct EditModel {
    var vertices: [Int: Int] = [:]
    var edges: [Link: Int] = [:]

    /// Choose the operation kind before its arguments so deletions stay common on dense graphs.
    var choices: [[Edit]] {
        let labels = vertices.keys.sorted()
        let insertions = (0 ..< 5).filter { vertices[$0] == nil }.map { Edit.insert(vertex: $0) }
        let removals = labels.map { Edit.remove(vertex: $0) }
        let connections = labels.flatMap { from in
            labels.filter { edges[Link(from, $0)] == nil }.map { Edit.connect(from: from, to: $0) }
        }
        let disconnections = edges.keys.sorted().map { Edit.disconnect(from: $0.from, to: $0.to) }
        return [insertions, insertions, connections, connections, removals, disconnections].filter { !$0.isEmpty }
    }

    mutating func apply(_ edit: Edit, step: Int) {
        switch edit {
            case .insert(let vertex): vertices[vertex] = step
            case .remove(let vertex):
                vertices[vertex] = nil
                edges = edges.filter { $0.key.from != vertex && $0.key.to != vertex }
            case .connect(let from, let to): edges[Link(from, to)] = step
            case .disconnect(let from, let to): edges[Link(from, to)] = nil
        }
    }

    static func features(_ trace: [Edit]) -> Set<String> {
        var labels: Set<String> = []
        var inserted: Set<Int> = []
        var connected: Set<Link> = []
        var model = Self()
        for (index, edit) in trace.enumerated() {
            switch edit {
                case .insert(let vertex):
                    if !inserted.insert(vertex).inserted { labels.insert("reused vertex label") }
                case .connect(let from, let to):
                    if from == to { labels.insert("self-loop") }
                    if !connected.insert(Link(from, to)).inserted { labels.insert("reconnected pair") }
                    if from != to && model.edges[Link(to, from)] != nil { labels.insert("opposite edges") }
                case .remove(let vertex):
                    let incident = model.edges.keys.filter { $0.from == vertex || $0.to == vertex }
                    if incident.isEmpty { labels.insert("removed isolated vertex") }
                    if incident.count > 1 { labels.insert("removed multiple incident edges") }
                    if model.edges[Link(vertex, vertex)] != nil { labels.insert("removed loop by vertex") }
                case .disconnect: labels.insert("explicit edge removal")
            }
            model.apply(edit, step: index + 1)
        }
        return labels
    }

    static func generate(_ rng: inout Generator) -> [Edit] {
        var model = Self()
        return (1 ... rng.draw(5 ... 24)).map { step in
            let groups = model.choices
            let choices = groups[rng.draw(0 ... groups.count - 1)]
            let edit = choices[rng.draw(0 ... choices.count - 1)]
            model.apply(edit, step: step)
            return edit
        }
    }

    /// Deleting an insertion can also disable later uses. Never send stale descriptors to a worker.
    static func enabled(_ edits: [Edit]) -> [Edit] {
        var model = Self()
        var enabled: [Edit] = []
        for edit in edits where model.choices.contains(where: { $0.contains(edit) }) {
            enabled.append(edit)
            model.apply(edit, step: enabled.count)
        }
        return enabled
    }

    static func smaller(_ edits: [Edit]) -> [[Edit]] {
        edits.indices.reversed().compactMap { index in
            var candidate = edits
            candidate.remove(at: index)
            let trace = enabled(candidate)
            return trace.isEmpty ? nil : trace
        }
    }

    /// Independent repeated relaxation over all live links, with no traversal or adjacency caches.
    var snapshot: EditSnapshot {
        var hops: [Int: Int] = [:]
        if let source = vertices.keys.min() { hops[source] = 0 }
        for _ in vertices.keys.dropFirst() {
            for link in edges.keys {
                guard let distance = hops[link.from] else { continue }
                hops[link.to] = min(hops[link.to] ?? .max, distance + 1)
            }
        }
        let rows = vertices.keys.map { label in
            EditSnapshot.Vertex(
                label: label,
                incoming: edges.keys.count { $0.to == label },
                outgoing: edges.keys.count { $0.from == label },
                hops: hops[label]
            )
        }
        return EditSnapshot(vertices: rows, links: Array(edges.keys), vertexProperties: Array(vertices.values), edgeProperties: Array(edges.values))
    }

    static func check(_ edits: [Edit], output: JSON) throws {
        let states = try output.decode([EditSnapshot].self)
        try require(states.count == edits.count, "missing edit snapshots", edits.count, states.count)
        var model = Self()
        for (index, edit) in edits.enumerated() {
            model.apply(edit, step: index + 1)
            let expected = model.snapshot
            let actual = states[index]
            func witness() -> [String: JSON] { ["step": .integer(index + 1), "edit": json(edit)] }
            try require(actual.links == expected.links, "edges after edit", expected.links, actual.links, witness())
            try require(actual.vertices == expected.vertices, "vertices, degrees and hop distances after edit", expected.vertices, actual.vertices, witness())
            let edgeRule = if case .remove = edit { "incident edge property lifetime" } else { "edge property lifetime" }
            try require(actual.edgeProperties == expected.edgeProperties, edgeRule, expected.edgeProperties, actual.edgeProperties, witness())
            try require(
                actual.vertexProperties == expected.vertexProperties,
                "vertex property lifetime",
                expected.vertexProperties,
                actual.vertexProperties,
                witness()
            )
        }
    }
}

extension Edit {
    fileprivate var description: String {
        switch self {
            case .insert(let vertex): "Insert vertex \(vertex)"
            case .remove(let vertex): "Remove vertex \(vertex)"
            case .connect(let from, let to): "Add edge \(from) → \(to)"
            case .disconnect(let from, let to): "Remove edge \(from) → \(to)"
        }
    }
}

extension EditBackend {
    var scenario: VerificationScenario {
        VerificationScenario(
            id,
            input: [Edit].self,
            generate: EditModel.generate,
            discovery: Discovery(classify: EditModel.features),
            validate: { edits in
                guard (1 ... 32).contains(edits.count), EditModel.enabled(edits) == edits else {
                    throw Usage("expected 1...32 enabled edits on labels 0...4, with one edge per ordered pair")
                }
            },
            check: EditModel.check,
            reduce: shrinking(EditModel.smaller),
            metrics: { ["edits": $0.count] },
            present: { edits, issue, root in
                var details = edits.enumerated().map { "\($0.offset + 1). \($0.element.description)" }
                var inspect: Location?
                if issue.rule.hasSuffix("property lifetime") {
                    details.append("Values list the insertion steps whose property objects are still alive.")
                    let file = self == .matrix ? "AdjacencyMatrix" : "AdjacencyList"
                    let anchor = issue.rule == "edge property lifetime" ? "func remove(edge:" : "func remove(vertex:"
                    inspect = locate("Sources/Graphs/GraphImplementations/\(file).swift", anchor, "Check property storage cleanup on removal.", root: root)
                }
                return Presentation(
                    summary: "\(self.rawValue) · \(edits.count) edits",
                    query: issue.witness["step"].map { "After step \($0.text)" },
                    details: details,
                    comparisons: EditBackend.allCases.filter { $0 != self }.map { ($0.id, edits) },
                    inspect: inspect,
                    probe: probeCase("EditTrace", self.rawValue, root: root)
                )
            }
        )
    }
}
