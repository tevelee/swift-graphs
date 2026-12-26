import Graphs
import Testing

@Test func partitionsPreserveGroupOrderAndMembership() {
    let groups = [[0, 1], [], [2]]
    let weak = ConnectedComponentsResult(components: groups)
    let strong = StronglyConnectedComponentsResult(components: groups)
    let communities = CommunityDetectionResult(communities: groups, modularity: 0.25)
    for partition in [weak.partition, strong.partition, communities.partition] {
        #expect(partition.groups == groups)
        #expect(partition.group(containing: 0) == [0, 1])
        #expect(partition.groupIndex(for: 2) == 2)
        #expect(partition.areInSameGroup(0, 1))
        #expect(!partition.areInSameGroup(8, 9))
        #expect(partition.group(containing: 8) == nil)
    }
    #expect(communities.modularity == 0.25)
    #expect(communities.vertexToCommunity == strong.vertexToComponent)
}

@Test func partitionUsesTheLastAssignmentAcrossEmptyGroups() {
    let groups = [[], [3, 5], [], [7, 3], []]
    let partition = VertexPartition(groups: groups)
    #expect(partition.groups == [[], [5], [], [7, 3], []])
    #expect(partition.vertexToGroup == [3: 3, 5: 1, 7: 3])
    #expect(partition.group(containing: 3) == [7, 3])
}

@Test func repeatedVerticesBelongOnlyToTheirLastGroup() {
    let partition = VertexPartition(groups: [[0, 1], [1, 2, 1], [3, 3]])
    #expect(partition.groups == [[0], [2, 1], [3]])
    for (index, group) in partition.groups.enumerated() {
        for member in group {
            #expect(partition.groupIndex(for: member) == index)
            #expect(partition.group(containing: member) == group)
        }
    }
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
    let quotient = graph.quotient(by: partition)
    #expect(quotient[0] == [0] && quotient[1] == [2, 1] && quotient[2] == [3])
    #expect(quotient.edgeCount == 2)
}

@Test func resultEqualityIncludesEmptyGroupsAndIgnoresMemberOrder() {
    func check<Result: Hashable>(_ make: ([[Int]]) -> Result) {
        let first = make([[1, 2]])
        let reordered = make([[2, 1]])
        let extra = make([[1, 2], []])
        #expect(first == reordered)
        #expect(first != extra)
        #expect(Set([first, reordered, extra]).count == 2)
        #expect(make([]) != make([[]]))
    }
    check { ConnectedComponentsResult(components: $0) }
    check { StronglyConnectedComponentsResult(components: $0) }
    check { CommunityDetectionResult(communities: $0, modularity: 0.25) }
}

@Test func quotientKeepsCrossingEdgesAndIsolatedGroups() throws {
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (0, 2), (2, 0), (2, 3)])
    let communities = CommunityDetectionResult(communities: [[0, 1], [], [2]])
    let q = graph.quotient(by: communities.partition)
    #expect(q.vertexCount == 3)
    #expect(q.edgeCount == 2)
    #expect(q[1]?.isEmpty == true)
    let crossing = try #require(q.edges(from: 0, to: 2).first)
    #expect(q[crossing].count == 2)
    #expect(q.edges(from: 2, to: 0).count == 1)
}

@Test func quotientKeepsParallelDescriptorsAcrossGroupBoundaries() throws {
    var graph = AdjacencyList()
    let a = graph.addVertex()
    let b = graph.addVertex()
    let c = graph.addVertex()
    let first = graph.addEdge(from: a, to: c)
    let other = graph.addEdge(from: b, to: c)
    let second = graph.addEdge(from: a, to: c)
    let expected = try [#require(first), #require(second), #require(other)]

    let quotient = graph.quotient(by: VertexPartition(groups: [[a, b], [c]]))
    let crossing = try #require(quotient.edges(from: 0, to: 1).first)
    #expect(quotient[crossing] == expected)
}

@Test func quotientSkipsUnassignedEndpointsAndContinuesScanning() throws {
    let graph = InlineGraph(vertices: [0, 1, 2]) { vertex in vertex == 1 ? [0, 2] : [] }
    let quotient = graph.quotient(by: VertexPartition(groups: [[1], [2]]))
    #expect(quotient.edgeCount == 1)
    let crossing = try #require(quotient.edges(from: 0, to: 1).first)
    #expect(quotient[crossing] == [.init(source: 1, destination: 2)])
}
