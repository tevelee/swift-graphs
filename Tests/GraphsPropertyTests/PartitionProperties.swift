import GraphChecks
import Graphs
import Testing

struct PartitionProperties {
    // All membership matrices for three groups and three vertices, including
    // empty groups, unassigned vertices and overlapping assignments.
    @Test func partitionLabelsMatchTheLastContainingGroup() {
        for mask in 0 ..< 512 {
            let groups = (0 ..< 3).map { group in
                (0 ..< 3).filter { vertex in mask & (1 << (3 * group + vertex)) != 0 }
            }
            let partition = VertexPartition(groups: groups)
            let labels = (0 ..< 3).map { vertex in groups.lastIndex { $0.contains(vertex) } }
            let expected = groups.indices.map { group in
                groups[group].filter { labels[$0] == group }
            }
            guard partition.groups == expected, partition.vertexToGroup.count == labels.compactMap({ $0 }).count else {
                Issue.record("Incorrect partition size or order for \(groups)")
                return
            }
            for vertex in labels.indices {
                let label = labels[vertex]
                guard partition.groupIndex(for: vertex) == label, partition.group(containing: vertex) == label.map({ expected[$0] }) else {
                    Issue.record("Incorrect membership of \(vertex) in \(groups)")
                    return
                }
                for other in labels.indices {
                    let same = label != nil && labels[other] == label
                    guard partition.areInSameGroup(vertex, other) == same else {
                        Issue.record("Incorrect pairing of \(vertex) and \(other) in \(groups)")
                        return
                    }
                }
            }
        }
    }

    // Insert by destination so the global edge order differs from incidence
    // order. Source 1 contributes two distinct parallel edges to every target.
    @Test func quotientRetainsEachCrossingIncidenceInOrder() {
        let arcs = (0 ..< 4).flatMap { target in
            [2, 0, 1, 3, 1].map { Arc(source: $0, target: target, weight: 1) }
        }
        let spec = GraphSpec(vertexCount: 4, arcs: arcs)
        let built = Built(spec)
        let order = spec.vertices.flatMap { source in arcs.indices.filter { arcs[$0].source == source } }

        // Each vertex can be unassigned or belong to one of three groups.
        for mask in 0 ..< 256 {
            let labels = spec.vertices.map { (mask >> (2 * $0)) & 3 }
            let groups = (0 ..< 3).map { group in
                spec.vertices.filter { labels[$0] == group }.map { built.vertices[$0] }
            }
            let quotient = built.graph.quotient(by: VertexPartition(groups: groups))
            var pairCount = 0
            for source in groups.indices {
                guard quotient[source] == groups[source] else {
                    Issue.record("Incorrect members of group \(source) for \(labels)")
                    return
                }
                for target in groups.indices where source != target {
                    let expected = order.filter { labels[arcs[$0].source] == source && labels[arcs[$0].target] == target }
                    if !expected.isEmpty { pairCount += 1 }
                    let actual = quotient.edges(from: source, to: target).map { quotient[$0].map(built.id) }
                    guard actual == (expected.isEmpty ? [] : [expected]) else {
                        Issue.record("Group \(source) → \(target) for \(labels) returned \(actual), expected \(expected)")
                        return
                    }
                }
            }
            guard quotient.vertexCount == groups.count, quotient.edgeCount == pairCount else {
                Issue.record("Unexpected quotient size for \(labels)")
                return
            }
        }
    }
}
