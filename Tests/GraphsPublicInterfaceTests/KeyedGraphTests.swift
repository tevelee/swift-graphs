import Foundation
import Graphs
import Testing

struct KeyedGraphTests {
    private struct Module: Identifiable, Codable, Equatable {
        let id: String
        var version = 1
    }

    private struct Dependency: Codable, Equatable {
        enum Kind: String, Codable { case build, test }
        var kind = Kind.build
        var cost = 1
    }

    private typealias Modules = KeyedGraph<String, Module, Dependency>

    /// App → UI → Core, App → Core, and Tool on its own.
    private func sample() -> Modules {
        var modules = Modules(vertices: ["App", "UI", "Core", "Tool"].map { Module(id: $0) }, key: \.id)
        modules.addEdge(from: "App", to: "UI", value: Dependency(cost: 2))
        modules.addEdge(from: "UI", to: "Core", value: Dependency(cost: 3))
        modules.addEdge(from: "App", to: "Core", value: Dependency(kind: .test, cost: 9))
        return modules
    }

    @Test func keysAreTheVerticesInInsertionOrder() {
        let modules = sample()
        #expect(Array(modules.vertices()) == ["App", "UI", "Core", "Tool"])
        #expect(modules.vertexCount == 4)
        #expect(Array(modules.successors(of: "App")) == ["UI", "Core"])
        #expect(Array(modules.predecessors(of: "Core")) == ["UI", "App"])
        #expect(modules.isIsolated(vertex: "Tool"))
        #expect(Array(modules.outgoingEdges(of: "missing")).isEmpty)
    }

    @Test func changingAValueKeepsTheVertexAndItsEdges() {
        var modules = sample()
        modules["Core"]?.version = 2
        modules["missing"]?.version = 5

        #expect(modules["Core"] == Module(id: "Core", version: 2))
        #expect(modules["missing"] == nil)
        #expect(modules.inDegree(of: "Core") == 2)
        #expect(modules.vertexCount == 4)
    }

    private final class ProbeKey: Hashable {
        var hashes = 0
        var comparisons = 0

        static func == (lhs: ProbeKey, rhs: ProbeKey) -> Bool {
            lhs.comparisons += 1
            return lhs === rhs
        }

        func hash(into hasher: inout Hasher) {
            hashes += 1
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test func removingParallelEdgesDoesNotCompareEveryEndpoint() {
        let source = ProbeKey()
        let destination = ProbeKey()
        var graph = KeyedGraph<ProbeKey, Void, Int>()
        graph[source] = ()
        graph[destination] = ()
        for value in 0 ..< 512 {
            graph.addEdge(from: source, to: destination, value: value)
        }
        let edges = graph.outgoingEdges(of: source)
        let copy = graph
        source.comparisons = 0
        destination.comparisons = 0
        for index in stride(from: 1, to: edges.count, by: 2) {
            graph.remove(edge: edges[index])
        }
        // Allow dictionary probes, but no endpoint comparisons across entire rows.
        #expect(source.comparisons + destination.comparisons < 16 * edges.count)
        let survivors = stride(from: 0, to: edges.count, by: 2).map { edges[$0] }
        #expect(graph.outgoingEdges(of: source) == survivors)
        #expect(graph.incomingEdges(of: destination) == survivors)
        #expect(copy.outgoingEdges(of: source) == edges)
        #expect(copy.incomingEdges(of: destination) == edges)
    }

    @Test func removingAnEdgeFromAnotherGraphChecksEndpointsBeforeItsID() throws {
        var graph = KeyedGraph<Int, Void, Int>()
        graph[0] = ()
        graph[1] = ()
        var other = graph
        let local = graph.addEdge(from: 0, to: 0, value: 1)
        let foreign = other.addEdge(from: 0, to: 1, value: 2)
        let loop = try #require(local)
        let edge = try #require(foreign)
        graph.remove(edge: edge)
        #expect(graph.contains(edge: loop))
        #expect(graph.outgoingEdges(of: 0) == [loop])
        #expect(graph.incomingEdges(of: 0) == [loop])
        graph.remove(edge: loop)
        #expect(graph.outDegree(of: 0) == 0)
        #expect(graph.inDegree(of: 0) == 0)
    }

    @Test func updatingVerticesAndAddingEdgesReuseKeyLookups() {
        let keys = (0 ..< 128).map { _ in ProbeKey() }
        var graph = KeyedGraph<ProbeKey, Int, Int>()
        for key in keys { graph[key] = 0 }

        let source = keys[17]
        let destination = keys[91]
        source.hashes = 0
        graph[source] = 1
        #expect(source.hashes <= 1)

        source.hashes = 0
        destination.hashes = 0
        graph.addEdge(from: source, to: destination, value: 2)
        #expect(source.hashes <= 1)
        #expect(destination.hashes <= 1)
        #expect(graph[source] == 1)
        #expect(graph.outgoingEdges(of: source) == graph.incomingEdges(of: destination))
        #expect(graph.edgeCount == 1)
    }

    @Test func addingLoopsAndParallelEdgesKeepsBothRowsIndependentOfCopies() throws {
        var graph = KeyedGraph<Int, String, Int>()
        graph[1] = "one"
        graph[2] = "two"
        let firstEdge = graph.addEdge(from: 1, to: 2, value: 10)
        let first = try #require(firstEdge)
        let original = graph

        let loopEdge = graph.addEdge(from: 1, to: 1, value: 20)
        let loop = try #require(loopEdge)
        let secondEdge = graph.addEdge(from: 1, to: 2, value: 30)
        let second = try #require(secondEdge)
        graph[1] = "updated"
        #expect(graph.outgoingEdges(of: 1) == [first, loop, second])
        #expect(graph.incomingEdges(of: 1) == [loop])
        #expect(graph.incomingEdges(of: 2) == [first, second])
        #expect(graph.edges().map { graph[$0] } == [10, 20, 30])
        #expect(original[1] == "one")
        #expect(original.edges() == [first])
        #expect(original.incomingEdges(of: 1).isEmpty)
        #expect(original.incomingEdges(of: 2) == [first])
    }

    @Test func repeatedEdgeUpdatesReuseUniqueStorage() throws {
        final class Buffer {}
        struct Payload {
            var buffer = Buffer()
            var copies = 0

            mutating func update() {
                if !isKnownUniquelyReferenced(&buffer) {
                    buffer = Buffer()
                    copies += 1
                }
            }
        }

        var graph = KeyedGraph<Int, Void, Payload>()
        graph[0] = ()
        let inserted = graph.addEdge(from: 0, to: 0, value: Payload())
        let edge = try #require(inserted)
        for _ in 0 ..< 64 { graph[edge].update() }
        #expect(graph[edge].copies == 0)

        let snapshot = graph
        for _ in 0 ..< 64 { graph[edge].update() }
        #expect(graph[edge].copies == 1)
        #expect(snapshot[edge].copies == 0)
    }

    @Test func throwingEdgeMutationPreservesChangesAndParallelValues() throws {
        enum Stop: Error { case requested }
        func update(_ value: inout [Int]?) throws {
            value = [1]
            throw Stop.requested
        }

        var graph = KeyedGraph<Int, Void, [Int]?>()
        graph[0] = ()
        let first = graph.addEdge(from: 0, to: 0, value: nil)
        let second = graph.addEdge(from: 0, to: 0, value: [3])
        let edge = try #require(first)
        let parallel = try #require(second)
        #expect(throws: Stop.requested) { try update(&graph[edge]) }
        graph[edge]?.append(2)
        #expect(graph[edge] == [1, 2])
        #expect(graph[parallel] == [3])
        graph[edge] = nil
        #expect(graph.contains(edge: edge))
        #expect(graph[edge] == nil)
    }

    @Test func removingAVertexRemovesItsEdgesOnBothSides() {
        var modules = sample()
        modules["UI"] = nil

        #expect(Array(modules.vertices()) == ["App", "Core", "Tool"])
        #expect(modules.edges().map { [$0.source, $0.destination] } == [["App", "Core"]])
        #expect(modules.edgeCount == 1)
        #expect(Array(modules.predecessors(of: "Core")) == ["App"])
    }

    @Test func parallelEdgesKeepSeparateValues() throws {
        var modules = sample()
        let added = modules.addEdge(from: "App", to: "UI", value: Dependency(kind: .test, cost: 7))
        let second = try #require(added)
        let first = try #require(modules.edge(from: "App", to: "UI"))

        #expect(first != second)
        modules[second].cost = 8
        #expect(modules[first].cost == 2)
        #expect(modules.edges(from: "App", to: "UI") == [first, second])

        modules.remove(edge: first)
        #expect(!modules.contains(edge: first))
        #expect(modules.edges(from: "App", to: "UI") == [second])
        #expect(modules[second].cost == 8)
    }

    @Test func aLoopIsRemovedWithItsVertex() {
        var modules = sample()
        modules.addEdge(from: "Tool", to: "Tool", value: Dependency())
        #expect(modules.outDegree(of: "Tool") == 1)
        #expect(modules.inDegree(of: "Tool") == 1)

        modules.remove(vertex: "Tool")
        #expect(modules.edgeCount == 3)
        #expect(!modules.contains(vertex: "Tool"))
    }

    @Test func edgesNeedBothEndpoints() {
        var modules = sample()
        #expect(modules.addEdge(from: "App", to: "missing", value: Dependency()) == nil)
        #expect(modules.addEdge(from: "missing", to: "App", value: Dependency()) == nil)
        #expect(modules.edgeCount == 3)
        #expect(modules.vertexCount == 4)
    }

    @Test func removingTwiceLeavesOtherEdgesAlone() throws {
        var modules = sample()
        let edge = try #require(modules.edge(from: "UI", to: "Core"))
        modules.remove(edge: edge)
        modules.remove(edge: edge)
        #expect(modules.edgeCount == 2)

        let replacement = modules.addEdge(from: "UI", to: "Core", value: Dependency(cost: 4))
        #expect(replacement != edge, "a new edge must not revive a removed descriptor")
        #expect(!modules.contains(edge: edge))
    }

    @Test func removingAVertexInvalidatesItsIncomingAndOutgoingDescriptors() throws {
        var modules = sample()
        let incoming = try #require(modules.edge(from: "App", to: "UI"))
        let outgoing = try #require(modules.edge(from: "UI", to: "Core"))
        modules.remove(vertex: "UI")
        for edge in [incoming, outgoing] {
            #expect(modules.source(of: edge) == nil)
            #expect(modules.destination(of: edge) == nil)
        }
    }

    private final class Counter { var comparisons = 0 }

    private struct CountedKey: Hashable {
        let id: Int
        let counter: Counter

        static func == (lhs: CountedKey, rhs: CountedKey) -> Bool {
            lhs.counter.comparisons += 1
            return lhs.id == rhs.id
        }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    @Test func pairLookupBoundsWorkByTheSmallerIncidenceRow() throws {
        let counter = Counter()
        let keys = (0 ... 1_024).map { CountedKey(id: $0, counter: counter) }
        let source = keys[0]
        let destination = keys[1]
        var graph = KeyedGraph<CountedKey, Void, Int>()
        for key in keys { graph[key] = () }
        for key in keys.dropFirst(2) { graph.addEdge(from: source, to: key, value: 0) }
        let one = graph.addEdge(from: source, to: destination, value: 1)
        graph.addEdge(from: destination, to: destination, value: 2)
        let two = graph.addEdge(from: source, to: destination, value: 3)
        let first = try #require(one)
        let second = try #require(two)

        counter.comparisons = 0
        let earliest = graph.edge(from: source, to: destination)
        let parallel = graph.edges(from: source, to: destination)
        // Allow a short prefix and dictionary probes but no full scan of the hub.
        #expect(counter.comparisons < 128)
        #expect(earliest == first)
        #expect(parallel == [first, second])
        graph.remove(edge: first)
        #expect(graph.edge(from: source, to: destination) == second)
        graph.remove(vertex: destination)
        #expect(graph.edge(from: source, to: destination) == nil)
        #expect(graph.edges(from: source, to: destination).isEmpty)
    }

    @Test func firstEdgeLookupSkipsIncomingEdgesOlderThanTheSourceRow() throws {
        let counter = Counter()
        let keys = (0 ... 3).map { CountedKey(id: $0, counter: counter) }
        let source = keys[0]
        let destination = keys[1]
        var graph = KeyedGraph<CountedKey, Void, Int>()
        for key in keys { graph[key] = () }
        for i in 0 ..< 1_024 { graph.addEdge(from: keys[2], to: destination, value: i) }
        for i in 0 ..< 8 { graph.addEdge(from: source, to: keys[3], value: i) }
        let edge = graph.addEdge(from: source, to: destination, value: 1)
        let first = try #require(edge)
        let parallel = graph.addEdge(from: source, to: destination, value: 2)
        let second = try #require(parallel)
        for i in 0 ..< 1_040 { graph.addEdge(from: source, to: keys[3], value: i) }

        counter.comparisons = 0
        let result = graph.edge(from: source, to: destination)
        #expect(counter.comparisons < 64)
        #expect(result == first)
        graph.remove(edge: first)
        #expect(graph.edge(from: source, to: destination) == second)
        graph.remove(edge: second)
        #expect(graph.edge(from: source, to: destination) == nil)
    }

    @Test func pairLookupKeepsTheEarliestEdgeWhenBothRowsAreLong() throws {
        var graph = KeyedGraph<Int, Void, Int>()
        for key in 0 ... 256 { graph[key] = () }
        for key in 1 ... 256 {
            graph.addEdge(from: key, to: 0, value: key)
            if key <= 128 { graph.addEdge(from: 0, to: key, value: key) }
        }
        let loop = graph.addEdge(from: 0, to: 0, value: 1)
        let first = try #require(loop)
        graph.addEdge(from: 0, to: 1, value: 2)
        let another = graph.addEdge(from: 0, to: 0, value: 3)
        let second = try #require(another)
        #expect(graph.edge(from: 0, to: 0) == first)
        #expect(graph.edges(from: 0, to: 0) == [first, second])
        #expect(graph.edge(from: 0, to: 1) == graph.outgoingEdges(of: 0).first)
    }

    @Test(arguments: [false, true])
    func vertexRemovalScansParallelEdgesLinearly(removeDestination: Bool) {
        let counter = Counter()
        let source = CountedKey(id: 1, counter: counter)
        let destination = CountedKey(id: 2, counter: counter)
        let count = 512
        var graph = KeyedGraph<CountedKey, Void, Int>()
        graph[source] = ()
        graph[destination] = ()
        for value in 0 ..< count {
            graph.addEdge(from: source, to: destination, value: value)
        }

        counter.comparisons = 0
        graph.remove(vertex: removeDestination ? destination : source)
        // Allow for dictionary probes while ruling out a row scan per occurrence.
        #expect(counter.comparisons <= 16 * count)
        #expect(graph.edgeCount == 0)
        #expect(graph.vertexCount == 1)
        #expect(graph.outgoingEdges(of: source).isEmpty)
        #expect(graph.incomingEdges(of: destination).isEmpty)
    }

    @Test func removingParallelEdgesPreservesInterleavedNeighborsAndCopies() {
        var graph = KeyedGraph<Int, Void, Int?>()
        for vertex in 0 ... 3 { graph[vertex] = () }
        for neighbor in [1, 2, 1, 2] {
            graph.addEdge(from: 0, to: neighbor, value: nil)
            graph.addEdge(from: 3, to: neighbor, value: graph.edgeCount)
            graph.addEdge(from: neighbor, to: 0, value: nil)
            graph.addEdge(from: neighbor, to: 3, value: graph.edgeCount)
            graph.addEdge(from: 0, to: 0, value: nil)
        }
        let original = graph
        let surviving = graph.edges().filter { $0.source != 0 && $0.destination != 0 }

        graph.remove(vertex: 0)
        #expect(graph.edges() == surviving)
        #expect(graph.edgeCount == 8)
        #expect(original.edgeCount == 20)
        for vertex in 1 ... 3 {
            #expect(graph.incomingEdges(of: vertex) == original.incomingEdges(of: vertex).filter { $0.source != 0 })
            #expect(graph.outgoingEdges(of: vertex) == original.outgoingEdges(of: vertex).filter { $0.destination != 0 })
        }
        for edge in original.edges() {
            #expect(graph.contains(edge: edge) == surviving.contains(edge))
            if graph.contains(edge: edge) { #expect(graph[edge] == original[edge]) }
        }
    }

    @Test func reversingAnswersWhatDependsOnAVertex() {
        #expect(sample().reversed().reachableVertices(from: "Core") == ["Core", "UI", "App"])
    }

    @Test func codingPreservesKeysValuesEdgesAndOrder() throws {
        var modules = sample()
        modules["Core"]?.version = 4
        modules.addEdge(from: "App", to: "UI", value: Dependency(kind: .test, cost: 7))
        modules["Tool"] = nil

        var decoded = try JSONDecoder().decode(Modules.self, from: JSONEncoder().encode(modules))

        func vertexValues(_ graph: Modules) -> [Module?] {
            graph.vertices().map { graph[$0] }
        }

        func endpoints(_ graph: Modules) -> [[String]] {
            graph.edges().map { [$0.source, $0.destination] }
        }

        func dependencies(_ graph: Modules, entering vertex: String? = nil) -> [Dependency] {
            let edges = vertex.map { graph.incomingEdges(of: $0) } ?? graph.edges()
            return edges.map { graph[$0] }
        }

        #expect(decoded.vertices() == modules.vertices())
        #expect(vertexValues(decoded) == vertexValues(modules))
        #expect(endpoints(decoded) == endpoints(modules))
        #expect(dependencies(decoded) == dependencies(modules))
        for vertex in modules.vertices() {
            #expect(Array(decoded.predecessors(of: vertex)) == Array(modules.predecessors(of: vertex)))
            #expect(Array(decoded.successors(of: vertex)) == Array(modules.successors(of: vertex)))
            #expect(dependencies(decoded, entering: vertex) == dependencies(modules, entering: vertex))
        }

        decoded.addEdge(from: "Core", to: "App", value: Dependency())
        #expect(Set(decoded.edges()).count == decoded.edgeCount)
    }

    @Test(arguments: [
        #"{"vertices":[{"key":"A","value":1}],"edges":[{"source":"A","destination":"B","value":1}]}"#,
        #"{"vertices":[{"key":"A","value":1},{"key":"A","value":2}],"edges":[]}"#,
    ])
    func decodingRejectsDanglingEdgesAndRepeatedKeys(json: String) {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(KeyedGraph<String, Int, Int>.self, from: Data(json.utf8))
        }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func savedPathsDoNotFollowDeletedEdgesBetweenLiveVertices() throws {
            var modules = sample()
            let edge = try #require(modules.edge(from: "UI", to: "Core"))
            let saved = modules.shortestPaths(from: "UI", using: .spfa(weight: .value(\.cost)))
            #expect(saved.path(to: "Core", in: modules)?.vertices == ["UI", "Core"])

            modules.remove(edge: edge)
            modules.addEdge(from: "UI", to: "Core", value: Dependency(cost: 7))
            #expect(modules.source(of: edge) == nil)
            #expect(modules.destination(of: edge) == nil)
            #expect(edge.source == "UI")
            #expect(edge.destination == "Core")
            #expect(saved.path(to: "Core", in: modules) == nil)
        }

        @Test func weightedSearchReadsEdgeValues() {
            let modules = sample()
            let path = modules.shortestPath(from: "App", to: "Core", using: .dijkstra(weight: .nonnegative(.value(\.cost))))
            #expect(path?.vertices == ["App", "UI", "Core"])

            let dependents = modules.reversed()
            let cost = dependents.costFromBase(.value(\.cost))
            #expect(dependents.shortestDistances(from: "Core", using: .dijkstra(weight: .nonnegative(cost)))["App"] == 5)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func sortingIncludesIsolatedVertices() {
            let order = sample().topologicalSort(using: .kahn())
            #expect(order.sortedVertices == ["App", "Tool", "UI", "Core"])
        }
    #endif

    @Test func graphsOfSendableValuesCrossTasks() async {
        var counts = KeyedGraph<String, Int, Int>()
        counts["a"] = 1
        counts["b"] = 2
        counts.addEdge(from: "a", to: "b", value: 3)
        let graph = counts
        let reached = await Task.detached { graph.reachableVertices(from: "a") }.value
        #expect(reached == ["a", "b"])
    }
}
