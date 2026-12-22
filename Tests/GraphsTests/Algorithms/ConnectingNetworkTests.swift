#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct ConnectingNetworkTests {
        /// Three towns are 4 apart. A junction in the middle is 2 away from each.
        private let towns = WeightedGraph<String, UInt>(edges: [
            ("A", "B", 4), ("B", "C", 4), ("C", "A", 4), ("A", "X", 2), ("X", "B", 2), ("C", "X", 2), ("X", "Farm", 1),
        ])

        @Test func aJunctionCanBeCheaperThanDirectLinks() throws {
            let network = try #require(towns.cheapestNetwork(connecting: ["A", "B", "C"], weight: .value))
            #expect(network.cost == 6)
            #expect(network.vertices == ["A", "B", "C", "X"])
            #expect(network.edges.count == 3)
            #expect(network.isOptimal)
        }

        @Test func twoPlacesGetAShortestPath() throws {
            let network = try #require(towns.cheapestNetwork(connecting: ["Farm", "C"], weight: .value))
            #expect(network.cost == 3)
            #expect(network.vertices == ["Farm", "X", "C"])
        }

        @Test func fewOrRepeatedPlacesAreFine() throws {
            #expect(try #require(towns.cheapestNetwork(connecting: [], weight: .value)).vertices.isEmpty)
            let single = try #require(towns.cheapestNetwork(connecting: ["A", "A"], weight: .value))
            #expect(single.vertices == ["A"])
            #expect(single.edges.isEmpty)
            #expect(single.cost == 0)
        }

        @Test func unconnectedPlacesHaveNoNetwork() {
            var islands = towns
            islands.addEdge(from: "Y", to: "Z", value: 1)
            #expect(islands.cheapestNetwork(connecting: ["A", "Z"], weight: .value) == nil)
            #expect(islands.cheapestNetwork(connecting: ["A", "Z"], weight: .value, using: .approximate) == nil)
            #expect(islands.cheapestNetwork(connecting: ["Nowhere"], weight: .value) == nil)
        }

        private struct Example: CustomStringConvertible {
            var count: Int
            var edges: [(Int, Int, UInt)]
            var places: [Int]
            var graph: WeightedGraph<Int, UInt> { WeightedGraph(vertices: Array(0 ..< count), edges: edges) }
            var description: String { "\(places) in \(edges)" }

            static func random(vertices: Int, edges: Int, places: Int, isConnected: Bool = false) -> Self {
                var list = (0 ..< edges).map { _ in (Int.random(in: 0 ..< vertices), Int.random(in: 0 ..< vertices), UInt.random(in: 0 ... 9)) }
                if isConnected { list += (1 ..< vertices).map { (Int.random(in: 0 ..< $0), $0, UInt.random(in: 5 ... 15)) } }
                return Self(count: vertices, edges: list, places: Array((0 ..< vertices).shuffled().prefix(places)))
            }

            /// The cheapest spanning tree of every set of vertices that contains the places.
            func cheapest() -> UInt? {
                let sorted = edges.sorted { $0.2 < $1.2 }
                return (0 ..< 1 << count).filter { set in places.allSatisfy { set & (1 << $0) != 0 } }.compactMap { set -> UInt? in
                    var group = Array(0 ..< count)
                    var (total, missing) = (UInt(0), set.nonzeroBitCount - 1)
                    for (a, b, cost) in sorted where set & (1 << a) != 0 && set & (1 << b) != 0 && group[a] != group[b] {
                        let (old, new) = (group[a], group[b])
                        for vertex in group.indices where group[vertex] == old { group[vertex] = new }
                        total += cost
                        missing -= 1
                    }
                    return missing == 0 ? total : nil
                }.min()
            }
        }

        /// A network is a tree that contains all places and has no loose ends elsewhere.
        private func check(_ network: ConnectingNetwork<Int, WeightedGraph<Int, UInt>.EdgeDescriptor, UInt>, for example: Example) {
            #expect(network.vertices.isSuperset(of: example.places))
            #expect(network.edges.count == network.vertices.count - 1)
            #expect(network.edges.reduce(0) { $0 + example.graph[$1] } == network.cost)
            var degrees: [Int: Int] = [:]
            var reached = Set(network.vertices.prefix(1))
            for _ in network.vertices {
                for edge in network.edges where reached.contains(edge.source) != reached.contains(edge.destination) {
                    reached.formUnion([edge.source, edge.destination])
                }
            }
            #expect(reached == network.vertices, "\(example)")
            for edge in network.edges {
                degrees[edge.source, default: 0] += 1
                degrees[edge.destination, default: 0] += 1
            }
            #expect(network.vertices.allSatisfy { degrees[$0, default: 0] > 1 || example.places.contains($0) }, "\(example)")
        }

        @Test func exactNetworksMatchEverySelection() {
            var solved = 0
            for round in 0 ..< 150 {
                let example = Example.random(vertices: 8, edges: Int.random(in: 5 ... 18), places: 2 + round % 5)
                let network = example.graph.cheapestNetwork(connecting: example.places, weight: .value)
                #expect(network?.cost == example.cheapest(), "\(example)")
                guard let network else { continue }
                #expect(network.isOptimal)
                check(network, for: example)
                solved += 1
            }
            #expect(solved > 20)
        }

        /// The method guarantees less than twice the lowest cost.
        @Test func approximateNetworksCostLessThanTwiceAsMuch() throws {
            for round in 0 ..< 60 {
                let example = Example.random(vertices: 30, edges: 50, places: 3 + round % 6, isConnected: true)
                let exact = try #require(example.graph.cheapestNetwork(connecting: example.places, weight: .value, using: .exact))
                let quick = try #require(example.graph.cheapestNetwork(connecting: example.places, weight: .value, using: .approximate))
                check(exact, for: example)
                check(quick, for: example)
                #expect(!quick.isOptimal)
                #expect(quick.cost >= exact.cost)
                #expect(quick.cost <= exact.cost * 2)
            }
        }

        /// If every vertex is a place, nothing remains to choose, and the network is a minimum spanning tree.
        @Test func connectingEverythingGivesASpanningTree() throws {
            let example = Example.random(vertices: 60, edges: 150, places: 60, isConnected: true)
            let network = try #require(example.graph.cheapestNetwork(connecting: example.places, weight: .value))
            check(network, for: example)
            #expect(network.cost == example.graph.minimumSpanningTree(weight: .value)?.totalWeight)
        }

        @Test func aCancelledTaskGetsNoNetwork() async {
            let towns = towns
            let isCancelled = await Task { () -> Bool in
                withUnsafeCurrentTask { $0?.cancel() }
                return (try? towns.withTaskCancellation { $0.cheapestNetwork(connecting: ["A", "C"], weight: .value)?.cost }) == nil
            }.value
            #expect(isCancelled)
        }
    }
#endif
