import Graphs
import Testing

@Test func partitionLabelsWorkAsAReadOnlyPropertyMap() {
    func labels(_ map: some PropertyMap<String, Int?>) -> [Int?] {
        ["A", "B", "C", "outside"].map { map[$0] }
    }
    let partition = VertexPartition(groups: [["A", "B"], [], ["C", "B"]])
    #expect(labels(partition) == [0, 2, 2, nil])
    #expect(partition["B"] == partition.groupIndex(for: "B"))
    #expect(partition["outside"] == nil)
    #expect(partition.mapValues { $0 ?? -1 }["outside"] == -1)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func routeFaresCanUseGroupLabelsAtBothEndpoints() {
        let routes = InlineGraph(edges: [("Home", "East"), ("East", "Work"), ("Home", "Park"), ("Park", "West"), ("West", "Work")])
        let zones = VertexPartition(groups: [["Home", "Park", "West", "Work"], ["East"]])
        let starts = zones.pullback(\SimpleEdge<String>.source)
        let ends = zones.pullback(\SimpleEdge<String>.destination)
        let fares = starts.combining(ends) { a, b in a != nil && a == b ? 1 : 4 }
        let cost = routes.shortestDistance(from: "Home", to: "Work", using: .dijkstra(weight: .nonnegative(.map(fares))))
        #expect(cost == 3)
    }
#endif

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
        #expect(make([[1], [2]]) != make([[2], [1]]))
        #expect(make([[1], [], [2]]) != make([[1], [2], []]))
        #expect(make([[1, 2], [2]]) == make([[1], [2]]))
    }
    check { VertexPartition(groups: $0) }
    check { ConnectedComponentsResult(components: $0) }
    check { StronglyConnectedComponentsResult(components: $0) }
    check { CommunityDetectionResult(communities: $0, modularity: 0.25) }
}

@Test func wrappingAPartitionDoesNotHashTheVerticesAgain() {
    final class Vertex: Hashable {
        var hashes = 0
        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            hashes += 1
            hasher.combine(ObjectIdentifier(self))
        }
    }

    let a = Vertex()
    let b = Vertex()
    let partition = VertexPartition(groups: [[a], [], [b, a]])
    a.hashes = 0
    b.hashes = 0
    let weak = ConnectedComponentsResult(partition: partition)
    let strong = StronglyConnectedComponentsResult(partition: partition)
    let communities = CommunityDetectionResult(partition: partition, modularity: 0.25)
    #expect(a.hashes == 0 && b.hashes == 0)
    for result in [weak.partition, strong.partition, communities.partition] {
        #expect(result.groups == [[], [], [b, a]])
        #expect(result.groupIndex(for: a) == 2)
        #expect(result.group(containing: b) == [b, a])
    }
    #expect(communities.modularity == 0.25)
    #expect(CommunityDetectionResult(partition: partition).modularity == 0)
}

@Test func unqualifiedResultInitializersStillAcceptGroups() {
    let weak = ConnectedComponentsResult<Int>.init
    let strong = StronglyConnectedComponentsResult<Int>.init
    let communities = CommunityDetectionResult<Int>.init
    let groups = [[1], [2]]
    #expect(weak(groups).components == groups)
    #expect(strong(groups).components == groups)
    #expect(communities(groups, 0.5).modularity == 0.5)
}

@Test func partitionKeysCanBeSharedAcrossAlgorithms() {
    let weak = ConnectedComponentsResult(components: [[1, 2], [], [3]])
    let strong = StronglyConnectedComponentsResult(components: [[2, 1], [], [3]])
    let first = CommunityDetectionResult(partition: weak.partition, modularity: 0.25)
    let second = CommunityDetectionResult(partition: strong.partition, modularity: 0.5)
    let labels = [weak.partition: "same groups"]
    #expect(labels[strong.partition] == "same groups")
    #expect(labels[first.partition] == "same groups")
    #expect(first.partition == second.partition)
    #expect(first != second)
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

// Sources 0 and 1 belong to one strong component. Both appear twice in the
// listing, while the two equal edges from 0 to 2 are genuine parallel links.
private final class RepeatedSources: BidirectionalGraph, VertexListGraph {
    var rows: [Int] = []
    var listed: [Int] = []

    func vertices() -> some Collection<Int> {
        [1, 0, 1, 2, 0].lazy.map { vertex in
            self.listed.append(vertex)
            return vertex
        }
    }

    func outgoingEdges(of vertex: Int) -> [Int] {
        rows.append(vertex)
        switch vertex {
            case 0: return [0, 2, 2]
            case 1: return [1, 3]
            default: return []
        }
    }
    func incomingEdges(of vertex: Int) -> [Int] {
        switch vertex {
            case 0: return [1]
            case 1: return [0]
            default: return [2, 2, 3]
        }
    }
    func source(of edge: Int) -> Int? { edge % 2 }
    func destination(of edge: Int) -> Int? { edge < 2 ? 1 - edge : 2 }
}

@Test func quotientStopsAtTheLastAssignedSourceAfterProcessingItsRow() throws {
    let graph = RepeatedSources()
    let partition = VertexPartition(groups: [[0], [], [1]])
    let result = graph.quotient(by: partition, initialEdgeValue: 0) { count, _ in count += 1 }
    #expect(graph.listed == [1, 0])
    #expect(graph.rows == [1, 0])
    let forward = try #require(result.edges(from: 0, to: 2).first)
    let reverse = try #require(result.edges(from: 2, to: 0).first)
    #expect(result[forward] == 1)
    #expect(result[reverse] == 1)
}

@Test func quotientVisitsEachAssignedSourceOnceAndKeepsParallelEdges() throws {
    let graph = RepeatedSources()
    let partition = VertexPartition(groups: [[0, 1], [], [2]])
    let quotient = graph.quotient(by: partition)
    let crossing = try #require(quotient.edges(from: 0, to: 2).first)
    #expect(graph.listed == [1, 0, 1, 2])
    #expect(graph.rows == [1, 0, 2])
    #expect(quotient[crossing] == [3, 2, 2])

    let counts = RepeatedSources().quotient(by: partition, initialEdgeValue: 0) { count, _ in count += 1 }
    let edge = try #require(counts.edges(from: 0, to: 2).first)
    #expect(counts[edge] == 3)
}

@Test func savedStrongComponentsReuseThePartitionWithoutASearch() throws {
    let saved = StronglyConnectedComponentsResult(components: [[0, 1], [2]])
    let crossing = saved.condensation(in: RepeatedSources())
    #expect(crossing.edgeCount == 1)
    let edge = try #require(crossing.edges(from: 0, to: 1).first)
    #expect(crossing[edge] == [3, 2, 2])

    let graph = RepeatedSources()
    let counts = saved.condensation(in: graph, initialEdgeValue: 0) { count, _ in count += 1 }
    let pair = try #require(counts.edges(from: 0, to: 1).first)
    #expect(counts[pair] == 3)
    #expect(graph.rows == [1, 0, 2])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func condensationCountsEachOriginalCrossingOnce() throws {
        for graph in [
            RepeatedSources().components.condensation(using: .tarjan()),
            RepeatedSources().components.condensation(using: .kosaraju()),
        ] {
            #expect(graph.edgeCount == 1)
            let edge = try #require(graph.edges().first)
            #expect(graph[edge] == [3, 2, 2])
        }
    }
#endif
