// Printing a result shows its answer. The synthesized text would list the lookup tables behind it,
// in an order that changes between runs.

private func ascending<C: Comparable, Element>(_: C.Type, _ a: Element, _ b: Element) -> Bool {
    guard let a = a as? C, let b = b as? C else { return false }
    return a < b
}

/// Sets and dictionaries iterate in a different order in every process. Print ascending values, or sort by text.
private func printingOrder<Element>(_ elements: some Sequence<Element>) -> [Element] {
    if let type = Element.self as? any Comparable.Type {
        return elements.sorted { ascending(type, $0, $1) }
    }
    return elements.map { (text: "\($0)", element: $0) }.sorted { $0.text < $1.text }.map(\.element)
}

/// Ignore omitted rows before printing or sorting keys. Distinct keys can share a label,
/// such as parallel pipes with the same endpoints. Break those ties by the rest of the line.
private func printedRows<Key: Hashable, Value>(_ entries: [Key: Value], suffix: (Key, Value) -> String?) -> [String] {
    var rows: [(key: Key, label: String, suffix: String)] = []
    for (key, value) in entries {
        guard let text = suffix(key, value) else { continue }
        rows.append((key, "\(key)", text))
    }
    if let type = Key.self as? any Comparable.Type {
        rows.sort { ascending(type, $0.key, $1.key) }
    } else {
        rows.sort { ($0.label, $0.suffix) < ($1.label, $1.suffix) }
    }
    return rows.map { $0.label + $0.suffix }
}

private func list(_ elements: some Sequence, separator: String = ", ", empty: String = "(empty)") -> String {
    let text = elements.map { "\($0)" }.joined(separator: separator)
    return text.isEmpty ? empty : text
}

private func lines(_ rows: [String]) -> String { list(rows, separator: "\n") }

private func groupLines<Vertex>(_ groups: [[Vertex]]) -> [String] { groups.map { list($0) } }

private func flowLines<Edge: Hashable, Flow: AdditiveArithmetic>(_ flows: [Edge: Flow]) -> [String] {
    printedRows(flows) { _, amount in amount == .zero ? nil : " (\(amount))" }
}

// MARK: - Values

extension Cost: CustomStringConvertible {
    /// The finite value, or `∞`.
    public var description: String {
        switch self {
            case .infinite: "∞"
            case .finite(let value): "\(value)"
        }
    }
}

extension Nonnegative: CustomStringConvertible {
    /// The checked value.
    public var description: String { "\(value)" }
}

extension UndirectedGraphView.EdgeDescriptor: CustomStringConvertible {
    /// The edge of the base graph, marked if this incidence crosses it backwards.
    public var description: String { flipped ? "\(base) (flipped)" : "\(base)" }
}

extension MatchingEdge: CustomStringConvertible {
    /// The two partners, such as `A – B`.
    public var description: String { "\(source) – \(destination)" }
}

// MARK: - Groups

extension VertexPartition: CustomStringConvertible {
    /// One line per group, such as `A, B`.
    public var description: String { lines(groupLines(groups)) }
}

extension ConnectedComponentsResult: CustomStringConvertible {
    /// One line per component, such as `A, B`.
    public var description: String { partition.description }
}

extension StronglyConnectedComponentsResult: CustomStringConvertible {
    /// One line per component, such as `A, B`.
    public var description: String { partition.description }
}

extension CommunityDetectionResult: CustomStringConvertible {
    /// One line per community, such as `A, B`, then the modularity.
    public var description: String { lines(groupLines(communities) + ["modularity: \(modularity)"]) }
}

extension CliqueDetectionResult: CustomStringConvertible {
    /// One line per clique, such as `A, B`.
    public var description: String { lines(groupLines(cliques)) }
}

extension GraphColoring: CustomStringConvertible {
    /// One line per color with its vertices, such as `0: A, B`.
    /// When distinct colors print the same label and have no natural order, their printed vertices break the tie.
    public var description: String {
        var groups: [Color: [Vertex]] = [:]
        for (vertex, color) in vertexColors {
            groups[color, default: []].append(vertex)
        }
        let rows = printedRows(groups) { _, vertices in ": \(list(printingOrder(vertices)))" }
        return lines(isProper ? rows : rows + ["not proper"])
    }
}

// MARK: - Orders

extension VertexOrdering: CustomStringConvertible {
    /// The vertices in order, such as `A, B, C`.
    public var description: String { list(orderedVertices) }
}

extension TraversalResult: CustomStringConvertible {
    /// The vertices in the order they were visited, such as `A, B, C`.
    public var description: String { list(vertices) }
}

extension TopologicalSortResult: CustomStringConvertible {
    /// The vertices in order, such as `A, B, C`, or the cycle that prevents one, such as `cycle: A → B → A`.
    public var description: String {
        guard hasCycle else { return list(sortedVertices) }
        return cycleVertices.isEmpty ? "cycle" : "cycle: \(list(cycleVertices + cycleVertices.prefix(1), separator: " → "))"
    }
}

extension Orbit: CustomStringConvertible {
    /// The walk up to its first repeated vertex, such as `1 → 2 → 4 → 2`.
    public var description: String { list(vertices + [vertices[cycleStart]], separator: " → ") }
}

extension CentralityResult: CustomStringConvertible {
    /// One line per vertex, highest score first, such as `A (0.5)`.
    public var description: String {
        lines(verticesByCentrality().map { "\($0) (\(centrality(for: $0)))" })
    }
}

// MARK: - Distances

extension BoundPaths: CustomStringConvertible {
    /// A summary of the saved row without reading the graph.
    public var description: String { unbound.description }
}

extension SingleSourceShortestPaths: CustomStringConvertible {
    /// One line per vertex, nearest first, such as `A (4)`. A vertex without a recorded distance shows `∞`.
    public var description: String {
        // Sorting is stable, so equally distant vertices keep their printing order.
        let nearest = printingOrder(distances.keys)
            .map { (vertex: $0, cost: distances[$0] ?? .infinite) }
            .sorted { $0.cost < $1.cost }
        var rows = nearest.map { "\($0.vertex) (\($0.cost))" }
        if hasNegativeCycle { rows.append("negative cycle") }
        if !isComplete { rows.append("incomplete") }
        return lines(rows)
    }
}

extension AllPairsShortestPaths: CustomStringConvertible {
    /// One line per source with the vertices it reaches, such as `A → B (4), C (9)`.
    public var description: String {
        let rows = printedRows(distances) { source, row in
            let reached = printedRows(row) { vertex, cost in
                guard vertex != source, cost != .infinite else { return nil }
                return " (\(cost))"
            }
            return reached.isEmpty ? "" : " → \(list(reached))"
        }
        return lines(rows)
    }
}

extension Eccentricities: CustomStringConvertible {
    /// One line per vertex, such as `A (4)`, then the radius and the diameter.
    public var description: String {
        guard let radius, let diameter else { return lines([]) }
        let rows = printedRows(values) { _, cost in " (\(cost))" }
        return lines(rows + ["radius: \(radius), diameter: \(diameter)"])
    }
}

// MARK: - Selected edges

extension MaximumFlowResult: CustomStringConvertible {
    /// The total, then one line per edge that carries flow, such as `A → B (4)`.
    public var description: String { lines(["flow: \(flowValue)"] + flowLines(edgeFlows)) }
}

extension MinimumCostFlowResult: CustomStringConvertible {
    /// The total and its cost, then one line per edge that carries flow, such as `A → B (4)`.
    public var description: String {
        lines(["flow: \(flowValue), cost: \(totalCost)\(isFeasible ? "" : ", demand not met")"] + flowLines(edgeFlows))
    }
}

extension MinimumCutResult: CustomStringConvertible {
    /// The weight, the two sides and the edges between them.
    public var description: String {
        lines([
            "weight: \(cutWeight)",
            "sides: \(list(printingOrder(partitionA))) | \(list(printingOrder(partitionB)))",
            "edges: \(list(cutEdges, empty: "none"))",
        ])
    }
}

extension ArticulationPointsResult: CustomStringConvertible {
    /// The cut vertices, then the bridges.
    public var description: String {
        "vertices: \(list(printingOrder(cutVertices), empty: "none"))\nbridges: \(list(bridges, empty: "none"))"
    }
}

extension GeneralMatchingResult: CustomStringConvertible {
    /// One line per pair, such as `A – B`, then the vertices left without a partner.
    public var description: String {
        let pairs = edges().map { "\($0)" }
        return lines(unmatchedVertices.isEmpty ? pairs : pairs + ["unmatched: \(list(printingOrder(unmatchedVertices)))"])
    }
}

extension MatchingResult: CustomStringConvertible {
    /// One line per pair, such as `A – B`, then the vertices left without a partner.
    public var description: String { matching.description }
}

extension MinimumSpanningForest: CustomStringConvertible {
    /// The total weight, then one line per selected link.
    public var description: String {
        let weight = if case .finite(let weight) = total { "\(weight)" } else { "does not fit \(Weight.self)" }
        return lines(["weight: \(weight)"] + edges().map { "\($0)" })
    }
}

extension MinimumSpanningTree: CustomStringConvertible {
    /// The total weight, then one line per selected link.
    public var description: String { forest.description }
}
