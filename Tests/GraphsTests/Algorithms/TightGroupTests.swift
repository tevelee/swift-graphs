#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct TightGroupTests {
        /// Four people who all know each other, two who know one of them, and somebody new.
        private let friends = InlineGraph(
            vertices: ["Ana", "Ben", "Cleo", "Dan", "Eva", "Finn", "New"],
            edges: [("Ana", "Ben"), ("Ana", "Cleo"), ("Ana", "Dan"), ("Ben", "Cleo"), ("Ben", "Dan"), ("Cleo", "Dan"), ("Dan", "Eva"), ("Eva", "Finn")]
        )

        @Test func coreNumbersFindTheTightestGroup() {
            let cores = friends.coreNumbers()
            #expect(cores["Ana"] == 3)
            #expect(cores["Eva"] == 1)
            #expect(cores["New"] == 0)
            #expect(cores["Unknown"] == 0)
            #expect(cores.maximum == 3)
            #expect(cores.vertices(atLeast: 3) == ["Ana", "Ben", "Cleo", "Dan"])
            #expect(cores.vertices(atLeast: 1) == ["Ana", "Ben", "Cleo", "Dan", "Eva", "Finn"])
            #expect(cores.vertices(atLeast: 4).isEmpty)
        }

        @Test func trianglesShowHowManyFriendsKnowEachOther() {
            let triangles = friends.triangles()
            #expect(triangles.count == 4)
            #expect(triangles.count(at: "Ana") == 3)
            #expect(triangles.count(at: "Eva") == 0)
            #expect(triangles.clustering(of: "Ana") == 1)
            #expect(triangles.clustering(of: "Dan") == 0.5)
            #expect(triangles.clustering(of: "Finn") == 0)
            #expect(triangles.clustering(of: "Unknown") == 0)
            #expect(abs(triangles.averageClustering - 3.5 / 7) < 1e-12)
            // Of 16 pairs of friends of the same person, 12 know each other.
            #expect(triangles.transitivity == 0.75)
        }

        @Test func emptyAndEdgelessGraphsHaveNoGroups() {
            let empty = InlineGraph<Int, SimpleEdge<Int>>(edges: [])
            #expect(empty.coreNumbers().maximum == 0)
            #expect(empty.coreNumbers().vertices(atLeast: 0).isEmpty)
            #expect(empty.triangles().averageClustering == 0)
            #expect(empty.triangles().transitivity == 0)
            #expect(InlineGraph(vertices: [1, 2], edges: []).coreNumbers().vertices(atLeast: 0) == [1, 2])
        }

        @Test func directionLoopsAndRepeatedEdgesDoNotMatter() {
            let edges = [(1, 2), (2, 3), (3, 1), (3, 4)]
            let plain = InlineGraph(edges: edges)
            let messy = InlineGraph(edges: edges + edges.map { ($0.1, $0.0) } + [(2, 3), (4, 4), (4, 4)])
            for graph in [plain, messy] {
                #expect((1 ... 4).map { graph.coreNumbers()[$0] } == [2, 2, 2, 1])
                #expect(graph.triangles().count == 1)
                #expect(graph.triangles().clustering(of: 3) == 1.0 / 3)
            }
            let twoWay = WeightedGraph<Int, Int>(edges: edges.map { ($0.0, $0.1, 1) }).undirected()
            #expect((1 ... 4).map { twoWay.coreNumbers()[$0] } == [2, 2, 2, 1])
            #expect(twoWay.triangles().count == 1)
        }

        @Test func resultsMatchTheirDefinitions() {
            for round in 0 ..< 150 {
                let count = 1 + round % 12
                let edges = (0 ..< Int.random(in: 0 ... count * 4)).map { _ in (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count)) }
                let graph = InlineGraph(vertices: Array(0 ..< count), edges: edges)
                var neighbors = [Set<Int>](repeating: [], count: count)
                for (a, b) in edges where a != b {
                    neighbors[a].insert(b)
                    neighbors[b].insert(a)
                }

                // Remove everybody with fewer than k neighbors until nothing changes.
                let cores = graph.coreNumbers()
                for k in 0 ... count {
                    var left = Set(0 ..< count)
                    while let next = left.first(where: { neighbors[$0].intersection(left).count < k }) { left.remove(next) }
                    #expect(Set(cores.vertices(atLeast: k)) == left, "\(edges)")
                }

                let triangles = graph.triangles()
                var total = 0
                for vertex in 0 ..< count {
                    let near = neighbors[vertex].sorted()
                    let known = near.reduce(0) { sum, a in sum + near.filter { $0 > a && neighbors[a].contains($0) }.count }
                    let pairs = near.count * (near.count - 1) / 2
                    #expect(triangles.count(at: vertex) == known, "\(edges)")
                    #expect(triangles.clustering(of: vertex) == (pairs == 0 ? 0 : Double(known) / Double(pairs)))
                    total += known
                }
                #expect(triangles.count == total / 3)
            }
        }

        @Test func aCancelledTaskGetsNoResult() async {
            let friends = friends
            let isCancelled = await Task { () -> [Bool] in
                withUnsafeCurrentTask { $0?.cancel() }
                return [
                    (try? friends.withTaskCancellation { $0.coreNumbers().maximum }) == nil,
                    (try? friends.withTaskCancellation { $0.triangles().count }) == nil,
                ]
            }.value
            #expect(isCancelled == [true, true])
        }
    }
#endif
