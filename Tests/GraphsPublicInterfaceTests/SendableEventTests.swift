import Graphs
import Testing

struct SendableEventTests {
    private func requireSendable<Event: Sendable>(_: Event.Type) {}

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func dijkstraForwardsEventsInOrder() async {
            typealias Roads = WeightedGraph<Int, UInt>
            let roads = Roads(edges: [(0, 1, 4), (0, 2, 1), (2, 1, 1)])
            let (events, sink) = AsyncStream<Dijkstra<Roads, UInt>.Event>.makeStream()
            let steps = Task {
                var vertices: [Int] = []
                for await event in events {
                    if case .vertexExamined(let vertex) = event { vertices.append(vertex) }
                }
                return vertices
            }

            var count = 0
            let route = roads.shortestPath(
                from: 0,
                to: 1,
                using: .dijkstra().observing { event in
                    count += 1
                    sink.yield(event)
                }
            )
            sink.finish()

            #expect(count > 0)
            #expect(route?.vertices == [0, 2, 1])
            #expect(await steps.value == [0, 2, 1])
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func dagEventsOnlyCarryEdges() {
            func check<G: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>(_: G.Type, _: Weight.Type)
            where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Sendable {
                requireSendable(DAGPaths<G, Weight>.Event.self)
            }
            check(AdjacencyList.self, Int.self)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
        @Test func arrivalEventsOnlyCarryVerticesAndTimes() {
            func check<G: IncidenceGraph>(_: G.Type) where G.VertexDescriptor: Hashable & Sendable {
                requireSendable(TimeDependentDijkstra<G, Int>.Event.self)
            }
            check(AdjacencyList.self)
        }
    #endif

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func flowEventsAndSelectedPayloadsCanCrossTasks() {
            typealias Search = Dinic<AdjacencyList, Int>
            requireSendable(Search.Event.self)
            requireSendable(Search.LevelAssignment.self)
            requireSendable(Search.FlowUpdate.self)
            requireSendable(Search.PathAugmentation.self)
        }
    #endif
}
