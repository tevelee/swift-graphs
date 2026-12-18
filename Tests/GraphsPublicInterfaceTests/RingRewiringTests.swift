#if !GRAPHS_USES_TRAITS || GRAPHS_GENERATION
    import Graphs
    import Testing

    struct RingRewiringTests {
        struct Stream: RandomNumberGenerator {
            var limit: Int
            var calls = 0
            var state: UInt64 = 123

            mutating func next() -> UInt64 {
                calls += 1
                if calls <= limit { return .max }
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return state
            }
        }

        /// Accepts the ring. A graph may refuse any later insertion, including a rollback.
        struct Ring: MutableGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            var vertices = 0
            var edges: [Int: [Int]] = [:]
            var removals = 0
            var attempts = 0
            var acceptsRewiring = false

            mutating func addVertex() -> Int {
                defer { vertices += 1 }
                return vertices
            }
            mutating func addEdge(from source: Int, to destination: Int) -> Int? {
                defer { attempts += 1 }
                guard acceptsRewiring || attempts < vertices else { return nil }
                edges[attempts] = [source, destination]
                return attempts
            }
            mutating func remove(edge: Int) {
                edges.removeValue(forKey: edge)
                removals += 1
            }
            mutating func remove(vertex: Int) { Issue.record("Unexpected vertex removal") }
        }

        @Test func refusedRewiresKeepTheOriginalDescriptors() {
            var ring = Ring()
            var rng = Stream(limit: 0)
            var skipped: [Int] = []
            WattsStrogatz<Ring>(averageDegree: 2, rewiringProbability: 1).appendRandomGraph(
                into: &ring,
                vertexCount: 6,
                using: &rng,
                observation: .init { event in
                    if case .rewiringSkipped(let source, _, _) = event { skipped.append(source) }
                }
            )
            #expect(skipped == Array(0 ..< 6))
            #expect(ring.removals == 0)
            #expect(ring.attempts == 12)
            for i in 0 ..< 6 { #expect(ring.edges[i] == [i, (i + 1) % 6]) }
        }

        @Test func repeatedUnavailableDrawsStillReachAnEligibleTarget() {
            var ring = Ring(acceptsRewiring: true)
            var rng = Stream(limit: 512)
            var rewired: [[Int]] = []
            WattsStrogatz<Ring>(averageDegree: 2, rewiringProbability: 1).appendRandomGraph(
                into: &ring,
                vertexCount: 4,
                using: &rng,
                observation: .init { event in
                    if case .edgeRewired(let source, _, let target) = event { rewired.append([source, target]) }
                }
            )
            #expect(rng.calls < 128)
            #expect(rewired.first == [0, 2])
            #expect(ring.edges.count == 4)
            #expect(Set(ring.edges.values.map { $0.sorted() }).count == 4)
            #expect(ring.edges.values.allSatisfy { $0[0] != $0[1] })
        }
    }
#endif
