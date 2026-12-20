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
    #expect(partition.groups == groups)
    #expect(partition.vertexToGroup == [3: 3, 5: 1, 7: 3])
    #expect(partition.group(containing: 3) == [7, 3])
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
