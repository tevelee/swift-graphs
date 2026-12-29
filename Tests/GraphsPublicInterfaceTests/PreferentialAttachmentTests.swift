#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Graphs
    import Testing

    struct PreferentialAttachmentTests {
        struct Stream: RandomNumberGenerator {
            var state: UInt64
            mutating func next() -> UInt64 {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return state
            }
        }

        final class Network: MutableGraph, BidirectionalGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var degrees = [1, 1]
            var pairs = [[0, 1]]
            var reads = 0
            let rejects: Bool

            init(rejects: Bool = false) { self.rejects = rejects }
            func addVertex() -> Int {
                degrees.append(0)
                return degrees.count - 1
            }
            func addEdge(from source: Int, to destination: Int) -> Int? {
                if rejects && (source < 6 || (source + destination) % 3 == 0) { return nil }
                degrees[source] += 1
                degrees[destination] += 1
                pairs.append([source, destination])
                return pairs.count - 1
            }
            func degree(of vertex: Int) -> Int {
                reads += 1
                return degrees[vertex]
            }
            func outgoingEdges(of vertex: Int) -> [Int] { pairs.indices.filter { pairs[$0][0] == vertex } }
            func incomingEdges(of vertex: Int) -> [Int] { pairs.indices.filter { pairs[$0][1] == vertex } }
            func source(of edge: Int) -> Int? { pairs[edge][0] }
            func destination(of edge: Int) -> Int? { pairs[edge][1] }
            func remove(vertex: Int) { Issue.record("Unexpected vertex removal") }
            func remove(edge: Int) { Issue.record("Unexpected edge removal") }
        }

        @Test func attachmentUsesNoDegreeQueries() {
            var graph = Network()
            var rng = Stream(state: 17)
            BarabasiAlbert<Network>(edgesPerVertex: 4).appendRandomGraph(into: &graph, vertexCount: 128, using: &rng)
            #expect(graph.pairs.count == 503)
            #expect(graph.reads == 0)
        }

        enum Event: Equatable {
            case vertex(Int)
            case selected(Int, [Int])
            case edge(Int, Int)
            case degree(Int, Int)
        }

        @Test(arguments: [false, true], [1, 3, 12])
        func agreesWithOneTicketPerIncidence(rejects: Bool, count: Int) {
            for seed in 0 ..< 16 {
                var rng = Stream(state: UInt64(seed))
                var expectedRNG = rng
                var plainRNG = rng
                let expected = Network(rejects: rejects)
                var events: [Event] = []
                for _ in 0 ..< 12 {
                    let vertex = expected.addVertex()
                    events.append(.vertex(vertex))
                    var available = Array(2 ..< vertex)
                    for _ in 0 ..< min(count, available.count) {
                        let tickets = available.flatMap { Array(repeating: $0, count: expected.degrees[$0]) }
                        let target = (tickets.isEmpty ? available : tickets).randomElement(using: &expectedRNG)!
                        events.append(.selected(target, available))
                        available.removeAll { $0 == target }
                        if expected.addEdge(from: vertex, to: target) != nil {
                            events.append(.edge(vertex, target))
                            events.append(.degree(target, expected.degrees[target]))
                        }
                    }
                }
                var graph = Network(rejects: rejects)
                var plain = Network(rejects: rejects)
                let strategy = BarabasiAlbert<Network>(edgesPerVertex: count)
                var actual: [Event] = []
                strategy.appendRandomGraph(
                    into: &graph,
                    vertexCount: 12,
                    using: &rng,
                    observation: .init { event in
                        switch event {
                            case .vertexAdded(let v): actual.append(.vertex(v))
                            case .targetSelected(let v, let candidates): actual.append(.selected(v, candidates))
                            case .edgeAdded(let u, let v): actual.append(.edge(u, v))
                            case .degreeUpdated(let v, let degree): actual.append(.degree(v, degree))
                        }
                    }
                )
                strategy.appendRandomGraph(into: &plain, vertexCount: 12, using: &plainRNG)
                #expect(graph.reads == 0 && plain.reads == 0)
                #expect(actual == events, "seed \(seed)")
                #expect(graph.pairs == expected.pairs && plain.pairs == expected.pairs, "seed \(seed)")
                #expect(rng.state == expectedRNG.state && plainRNG.state == expectedRNG.state, "seed \(seed)")
            }
        }
    }
#endif
