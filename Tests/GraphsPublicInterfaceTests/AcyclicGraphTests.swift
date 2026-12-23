import Foundation
import Graphs
import Testing

struct AcyclicGraphTests {
    private struct Job: Codable, Equatable, Sendable {
        var days = 1
    }

    private typealias Plan = AcyclicGraph<String, Job, Int>

    /// Design → Build → Test → Ship, Design → Docs → Ship.
    private func sample() throws -> Plan {
        var plan = Plan()
        for name in ["Ship", "Test", "Build", "Docs", "Design"] { plan[name] = Job(days: name.count) }
        for (value, pair) in [("Design", "Build"), ("Build", "Test"), ("Test", "Ship"), ("Design", "Docs"), ("Docs", "Ship")].enumerated() {
            try plan.addEdge(from: pair.0, to: pair.1, value: value)
        }
        return plan
    }

    private func isInOrder<Key, VertexValue, EdgeValue>(_ graph: AcyclicGraph<Key, VertexValue, EdgeValue>) -> Bool {
        let order = Array(graph.topologicalOrder)
        guard order.count == graph.vertexCount, Set(order) == Set(graph.vertices()) else { return false }
        let ranks = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        return graph.edges().allSatisfy { ranks[$0.source, default: .max] < ranks[$0.destination, default: .min] }
    }

    // MARK: - Refusing cycles

    @Test func anEdgeThatWouldCloseACycleIsRefused() throws {
        var plan = try sample()
        let (edges, order) = (plan.edges(), Array(plan.topologicalOrder))
        #expect(throws: AcyclicGraphError.cycle(["Ship", "Design", "Docs", "Ship"])) {
            try plan.addEdge(from: "Ship", to: "Design", value: 9)
        }
        // The graph is as it was.
        #expect(plan.edges() == edges)
        #expect(Array(plan.topologicalOrder) == order)
        #expect(plan.inDegree(of: "Design") == 0)
    }

    @Test func theErrorSaysWhatIsWrong() {
        #expect("\(AcyclicGraphError.cycle(["Test", "Build", "Test"]))" == "The graph would have a cycle: Test → Build → Test")
        #expect("\(AcyclicGraphError.missingVertex("Party"))" == "The graph has no vertex Party")
    }

    @Test func aVertexCannotDependOnItself() throws {
        var plan = try sample()
        #expect(throws: AcyclicGraphError.cycle(["Docs", "Docs"])) { try plan.addEdge(from: "Docs", to: "Docs", value: 0) }
        var names = AcyclicGraph<String, Void, Void>()
        #expect(throws: AcyclicGraphError.cycle(["New", "New"])) { try names.addEdge(from: "New", to: "New") }
        #expect(names.vertexCount == 0)
    }

    @Test func anEdgeNeedsBothVertices() throws {
        var plan = try sample()
        #expect(throws: AcyclicGraphError.missingVertex("Party")) { try plan.addEdge(from: "Ship", to: "Party", value: 0) }
        #expect(throws: AcyclicGraphError.missingVertex("Party")) { try plan.addEdge(from: "Party", to: "Ship", value: 0) }
        #expect(plan.vertexCount == 5 && plan.edgeCount == 5)
    }

    @Test func youCanAskFirst() throws {
        let plan = try sample()
        #expect(plan.canAddEdge(from: "Docs", to: "Test"))
        #expect(plan.canAddEdge(from: "Design", to: "Ship"))
        #expect(!plan.canAddEdge(from: "Ship", to: "Docs"))
        #expect(!plan.canAddEdge(from: "Docs", to: "Docs"))
        #expect(!plan.canAddEdge(from: "Docs", to: "Party"))
        // A graph without vertex values adds what is missing.
        #expect(AcyclicGraph<String, Void, Int>().canAddEdge(from: "A", to: "B"))
        #expect(!AcyclicGraph<String, Void, Int>().canAddEdge(from: "A", to: "A"))
    }

    @Test func removingAnEdgeMakesRoomForAnother() throws {
        var plan = try sample()
        let edge = try #require(plan.edge(from: "Docs", to: "Ship"))
        plan.remove(edge: edge)
        try plan.addEdge(from: "Ship", to: "Docs", value: 7)
        #expect(isInOrder(plan))
        #expect(plan[from: "Ship", to: "Docs"] == 7)
        #expect(!plan.contains(edge: edge))
    }

    // MARK: - Editing

    @Test func valuesAndEdgesWorkLikeInAKeyedGraph() throws {
        var plan = try sample()
        plan["Docs"]?.days = 9
        #expect(plan["Docs"] == Job(days: 9))
        #expect(plan["Party"] == nil && plan.contains(vertex: "Docs") && !plan.contains(vertex: "Party"))

        let second = try plan.addEdge(from: "Docs", to: "Ship", value: 40)
        plan[second] += 2
        #expect(plan.edges(from: "Docs", to: "Ship").map { plan[$0] } == [4, 42])
        #expect(plan[from: "Docs", to: "Ship"] == 4)
        #expect(Array(plan.successors(of: "Design")) == ["Build", "Docs"])
        #expect(Array(plan.predecessors(of: "Ship")) == ["Test", "Docs", "Docs"])
        #expect(Array(plan.vertices()) == ["Ship", "Test", "Build", "Docs", "Design"])

        plan["Docs"] = nil
        #expect(plan.vertexCount == 4 && plan.edgeCount == 3)
        #expect(Array(plan.topologicalOrder) == ["Design", "Build", "Test", "Ship"])
    }

    @Test func aGraphWithoutVertexValuesAddsMissingEndpoints() throws {
        var names = AcyclicGraph<String, Void, Void>()
        try names.addEdge(from: "UI", to: "App")
        try names.addEdge(from: "Core", to: "UI")
        try names.addEdge(from: "Core", to: "App")
        #expect(Array(names.vertices()) == ["UI", "App", "Core"])
        #expect(Array(names.topologicalOrder) == ["Core", "UI", "App"])
        #expect("\(names)" == "UI → App\nApp\nCore → UI, App")
    }

    @Test func copiesAreIndependent() throws {
        let plan = try sample()
        var copy = plan
        copy["Design"] = nil
        copy["Party"] = Job()
        try copy.addEdge(from: "Party", to: "Build", value: 1)
        #expect(Array(plan.topologicalOrder).first == "Design")
        #expect(!plan.contains(vertex: "Party"))
        #expect(isInOrder(plan) && isInOrder(copy))
    }

    // MARK: - Starting from other graphs

    @Test func aKeyedGraphCanBecomeAcyclicAndBack() throws {
        var keyed = KeyedGraph<String, Job, Int>()
        for name in ["C", "B", "A", "Alone"] { keyed[name] = Job() }
        let added = keyed.addEdge(from: "A", to: "B", value: 1)
        let edge = try #require(added)
        keyed.addEdge(from: "B", to: "C", value: 2)

        var plan = try AcyclicGraph(keyed)
        #expect(isInOrder(plan))
        #expect(plan[edge] == 1)
        try plan.addEdge(from: "Alone", to: "A", value: 3)
        let back = KeyedGraph(plan)
        #expect(Array(back.vertices()) == ["C", "B", "A", "Alone"])
        #expect(back[edge] == 1 && back[from: "Alone", to: "A"] == 3)

        // The first edge into the cycle comes from outside.
        keyed["Outside"] = Job()
        keyed.addEdge(from: "Outside", to: "A", value: 9)
        keyed.addEdge(from: "C", to: "A", value: 9)
        do {
            _ = try AcyclicGraph(keyed)
            Issue.record("The graph has a cycle")
        } catch AcyclicGraphError<String>.cycle(let cycle) {
            #expect(cycle.count == 4 && cycle.first == cycle.last && Set(cycle) == ["A", "B", "C"])
            #expect(zip(cycle, cycle.dropFirst()).allSatisfy { keyed.edge(from: $0, to: $1) != nil })
        }
    }

    @Test func aListOfEdgesIsEnough() throws {
        let names = try AcyclicGraph(vertices: ["Tool"], edges: [("UI", "App"), ("Core", "UI")])
        #expect(Array(names.vertices()) == ["Tool", "UI", "App", "Core"])
        #expect(isInOrder(names))
        let costs = try AcyclicGraph(edges: [("UI", "App", 2), ("Core", "UI", 3)])
        #expect(costs[from: "Core", to: "UI"] == 3)
        #expect(throws: AcyclicGraphError<Int>.self) { try AcyclicGraph(edges: [(1, 2), (2, 3), (3, 1)]) }
    }

    @Test func aSavedGraphKeepsItsRule() throws {
        let plan = try sample()
        let data = try JSONEncoder().encode(plan)
        let copy = try JSONDecoder().decode(Plan.self, from: data)
        #expect(isInOrder(copy))
        #expect("\(copy)" == "\(plan)")
        #expect(copy["Docs"] == plan["Docs"])
        // The format is the one of a keyed graph.
        #expect(try "\(JSONDecoder().decode(KeyedGraph<String, Job, Int>.self, from: data))" == "\(plan)")

        let tangled = WeightedGraph<String, Int> {
            ("A", "B", 1)
            ("B", "A", 1)
        }
        let saved = try JSONEncoder().encode(tangled)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(AcyclicGraph<String, Void, Int>.self, from: saved) }
    }

    // MARK: - Algorithms

    private func levels<G: TopologicallyOrderedGraph>(of graph: G) -> [G.VertexDescriptor: Int] where G.VertexDescriptor: Hashable {
        var levels: [G.VertexDescriptor: Int] = [:]
        for vertex in graph.topologicalOrder {
            for next in graph.successors(of: vertex) { levels[next] = max(levels[next, default: 0], levels[vertex, default: 0] + 1) }
        }
        return levels
    }

    @Test func theOrderIsReadyForAlgorithms() throws {
        let plan = try sample()
        #expect(levels(of: plan) == ["Build": 1, "Test": 2, "Docs": 1, "Ship": 3])
        #expect(levels(of: plan.reversed()) == ["Test": 1, "Docs": 1, "Build": 2, "Design": 3])
        #expect(levels(of: plan.filterVertices { $0 != "Test" }) == ["Build": 1, "Docs": 1, "Ship": 2])
        #expect(Array(plan.topologicalOrder.reversed()) == Array(plan.topologicalOrder).reversed())
        #expect(plan.shortestPath(from: "Design", to: "Ship")?.vertices == ["Design", "Docs", "Ship"])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func algorithmsForOrderedGraphsNeedNoView() throws {
            let plan = try sample()
            let view = try #require(KeyedGraph(plan).acyclicView())
            #expect(plan.longestPath(weight: .value)?.vertices == ["Design", "Docs", "Ship"])
            #expect(plan.longestPath(from: "Design", to: "Ship", weight: .uniform(1))?.vertices == ["Design", "Build", "Test", "Ship"])
            #expect(plan.pathCounts(from: "Design") == view.pathCounts(from: "Design"))
            #expect(plan.pathCounts(from: "Design")?["Ship"] == 2)
            #expect(isInOrder(try AcyclicGraph(edges: plan.edges().map { ($0.source, $0.destination) })))
            #expect(plan.topologicalSort().sortedVertices.count == 5)
            var reducible = plan
            let shortcut = try reducible.addEdge(from: "Design", to: "Ship", value: 9)
            let reduced = try #require(reducible.transitiveReduction())
            #expect(reduced.edgeCount == 5 && !reduced.edges().contains(shortcut))
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func distancesUseTheOrder() throws {
            let plan = try sample()
            #expect(plan.shortestPath(from: "Design", to: "Ship", using: .dag(weight: .value))?.vertices == ["Design", "Build", "Test", "Ship"])
        }
    #endif

    // MARK: - Random edits

    @Test(arguments: 0 ..< 60)
    func everyEditKeepsTheOrder(seed: Int) throws {
        var random = SplitMix(state: UInt64(seed))
        func pick(_ count: Int) -> Int { Int(random.next() % UInt64(count)) }
        let size = 4 + pick(20)
        // Graphs with few edges have longer paths.
        let limit = size * (1 + seed % 3)
        var graph = AcyclicGraph<Int, Int, Int>()
        var edges: [KeyedEdge<Int>] = []
        func reaches(_ start: Int, _ end: Int) -> Bool {
            var (seen, stack) = (Set([start]), [start])
            while let vertex = stack.popLast() {
                if vertex == end { return true }
                for edge in edges where edge.source == vertex && seen.insert(edge.destination).inserted { stack.append(edge.destination) }
            }
            return false
        }
        for step in 0 ..< 300 {
            let (source, destination) = (pick(size), pick(size))
            switch pick(12) {
                case 0:
                    graph[source] = nil
                    edges.removeAll { $0.source == source || $0.destination == source }
                case let choice where !edges.isEmpty && (choice == 1 || edges.count > limit):
                    graph.remove(edge: edges.remove(at: pick(edges.count)))
                case 2, 3:
                    graph[source] = step
                default:
                    let isAllowed = graph.contains(vertex: source) && graph.contains(vertex: destination) && !reaches(destination, source)
                    #expect(graph.canAddEdge(from: source, to: destination) == isAllowed)
                    do {
                        edges.append(try graph.addEdge(from: source, to: destination, value: step))
                        #expect(isAllowed)
                    } catch AcyclicGraphError<Int>.cycle(let cycle) {
                        #expect(!isAllowed)
                        #expect(cycle.first == source && cycle.last == source && cycle.dropFirst().first == destination)
                        let isConnected = zip(cycle.dropFirst(), cycle.dropFirst(2)).allSatisfy { pair in
                            edges.contains { $0.source == pair.0 && $0.destination == pair.1 }
                        }
                        #expect(isConnected)
                    } catch AcyclicGraphError<Int>.missingVertex(let vertex) {
                        #expect(!graph.contains(vertex: vertex))
                    }
            }
            #expect(isInOrder(graph))
            #expect(Set(graph.edges()) == Set(edges))
        }
    }

    private struct SplitMix {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var bits = state
            bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
            bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
            return bits ^ (bits >> 31)
        }
    }

    // MARK: - Work

    private final class Tally: @unchecked Sendable { var hashes = 0 }

    private struct CountedKey: Hashable, @unchecked Sendable {
        let id: Int
        let tally: Tally

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

        func hash(into hasher: inout Hasher) {
            tally.hashes += 1
            hasher.combine(id)
        }
    }

    private func hashes(_ vertices: some Sequence<Int>, _ pairs: [(Int, Int)], asking question: (Int, Int)? = nil) throws -> Int {
        let tally = Tally()
        func key(_ id: Int) -> CountedKey { CountedKey(id: id, tally: tally) }
        var graph = AcyclicGraph<CountedKey, Int, Void>()
        for id in vertices { graph[key(id)] = id }
        tally.hashes = 0
        for (source, destination) in pairs { try graph.addEdge(from: key(source), to: key(destination)) }
        if let question {
            tally.hashes = 0
            #expect(graph.canAddEdge(from: key(question.0), to: key(question.1)))
        }
        let count = tally.hashes
        #expect(isInOrder(graph))
        return count
    }

    /// The vertices are listed in the opposite order of the edges, so every edge changes the order.
    @Test func unluckyOrdersStayFast() throws {
        let count = 2_000
        let rest = 0 ..< count - 1
        #expect(try hashes(0 ..< count, rest.map { ($0 + 1, $0) }) < 20 * count)
        #expect(try hashes(0 ..< count, rest.map { (count - 1 - $0, count - 2 - $0) }) < 20 * count)
        #expect(try hashes(0 ..< count, rest.map { (count - 1, $0) }) < 20 * count)
        #expect(try hashes(0 ..< count, rest.map { ($0 + 1, 0) }) < 20 * count)
    }

    @Test func manyPathsAreNotFollowedTwice() throws {
        // Two rows of 12 diamonds each, so 4,096 paths lead from the start of a row to its end.
        var rows: [(Int, Int)] = []
        for start in [0, 37] {
            for top in stride(from: start, to: start + 36, by: 3) {
                rows += [(top, top + 1), (top, top + 2)]
                rows += [(top + 1, top + 3), (top + 2, top + 3)]
            }
        }
        #expect(try hashes(0 ..< 74, rows, asking: (73, 0)) < 200)
    }

    @Test func aDenseGraphStaysFast() throws {
        // Each vertex leads to the 20 before it.
        var random = SplitMix(state: 1)
        var pairs: [(edge: (Int, Int), rank: UInt64)] = []
        for source in 0 ..< 200 {
            for destination in max(0, source - 20) ..< source { pairs.append(((source, destination), random.next())) }
        }
        pairs.sort { $0.rank < $1.rank }
        #expect(try hashes(0 ..< 200, pairs.map(\.edge)) < 30 * pairs.count)
    }

    @Test func onlyVerticesInTheWayMatter() throws {
        // 0 → 1 → … → 499 → 501 and 500 → 502 → … → 999. Only 500 and 501 are between the ends of a new edge from 501 to 500.
        let first = (0 ..< 499).map { ($0, $0 + 1) } + [(499, 501)]
        let second = [(500, 502)] + (502 ..< 999).map { ($0, $0 + 1) }
        #expect(try hashes(0 ..< 1_000, first + second, asking: (501, 500)) < 20)
    }
}
