import CompilationTesting
import Testing

// Region isolation runs after type checking. Compile each client through
// SIL generation so the diagnostics include uses after the transfer.
@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct ActorTransferTests {
    @Test func moveAGraphOnce() async {
        await assertCompilation {
            """
            import Graphs
            final class Link { var count = 0 }
            actor Worker {
                func update(_ graph: sending AdjacencyList, at v: AdjacencyList.Vertex) {
                    graph[v][PredecessorEdgeProperty<Link>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let link = Link()
                var graph = AdjacencyList()
                let vertex = graph.addVertex()
                graph[vertex][PredecessorEdgeProperty<Link>.self] = link
                await worker.update(graph, at: vertex)
            }
            """
        } diagnostics: {
            ""
        }
    }

    @Test func keepAnAliasToAGraphProperty() async {
        await assertCompilation {
            """
            import Graphs
            final class Link { var count = 0 }
            actor Worker {
                func update(_ graph: sending AdjacencyList, at v: AdjacencyList.Vertex) {
                    graph[v][PredecessorEdgeProperty<Link>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let link = Link()
                var graph = AdjacencyList()
                let vertex = graph.addVertex()
                graph[vertex][PredecessorEdgeProperty<Link>.self] = link
                await worker.update(graph, at: vertex)
                print(link.count)
            }
            """
        } diagnostics: {
            """
            import Graphs
            final class Link { var count = 0 }
            actor Worker {
                func update(_ graph: sending AdjacencyList, at v: AdjacencyList.Vertex) {
                    graph[v][PredecessorEdgeProperty<Link>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let link = Link()
                var graph = AdjacencyList()
                let vertex = graph.addVertex()
                graph[vertex][PredecessorEdgeProperty<Link>.self] = link
                await worker.update(graph, at: vertex)
                             ˄
                             ╰─ error: sending 'graph' risks causing data races [#SendingRisksDataRace]
                             ╰─ note: 'graph' used after being passed as a 'sending' parameter; Later uses could race
                print(link.count)
                           ˄
                           ╰─ note: access can happen concurrently
            }
            """
        }
    }

    @Test func retainABreadthFirstPredecessor() async {
        await assertCompilation {
            """
            import Graphs
            final class Link: EdgeProtocol {
                let source = 0, destination = 1
                var count = 0
            }
            actor Worker {
                func update(_ values: VertexPropertyValues) {
                    values[PredecessorEdgeProperty<Link>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let link = Link()
                let graph = LazyIncidenceGraph(edges: { $0 == 0 ? [link] : [] })
                let visits = graph.search(from: 0, using: .bfs())
                let properties = Array(visits).last!.propertyMap[1]
                await worker.update(properties)
                print(link.count)
            }
            """
        } diagnostics: {
            """
            import Graphs
            final class Link: EdgeProtocol {
                let source = 0, destination = 1
                var count = 0
            }
            actor Worker {
                func update(_ values: VertexPropertyValues) {
                    values[PredecessorEdgeProperty<Link>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let link = Link()
                let graph = LazyIncidenceGraph(edges: { $0 == 0 ? [link] : [] })
                let visits = graph.search(from: 0, using: .bfs())
                let properties = Array(visits).last!.propertyMap[1]
                await worker.update(properties)
                             ˄
                             ╰─ error: sending 'properties' risks causing data races [#SendingRisksDataRace]
                             ╰─ note: sending main actor-isolated 'properties' to actor-isolated instance method 'update' risks causing data races between actor-isolated and main actor-isolated uses
                print(link.count)
            }
            """
        }
    }

    @Test func keepAnAliasToACustomEdgeProperty() async {
        await assertCompilation {
            """
            import Graphs
            enum Tag<T>: EdgeProperty {
                static var defaultValue: T? { nil }
            }
            final class Box { var count = 0 }
            actor Worker {
                func update(_ values: EdgePropertyValues) {
                    values[Tag<Box>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let box = Box()
                var values = EdgePropertyValues()
                values[Tag<Box>.self] = box
                await worker.update(values)
                print(box.count)
            }
            """
        } diagnostics: {
            """
            import Graphs
            enum Tag<T>: EdgeProperty {
                static var defaultValue: T? { nil }
            }
            final class Box { var count = 0 }
            actor Worker {
                func update(_ values: EdgePropertyValues) {
                    values[Tag<Box>.self]?.count += 1
                }
            }
            @MainActor func run(_ worker: Worker) async {
                let box = Box()
                var values = EdgePropertyValues()
                values[Tag<Box>.self] = box
                await worker.update(values)
                             ˄
                             ╰─ error: sending 'values' risks causing data races [#SendingRisksDataRace]
                             ╰─ note: sending 'values' to actor-isolated instance method 'update' risks causing data races between actor-isolated and local main actor-isolated uses
                print(box.count)
                          ˄
                          ╰─ note: access can happen concurrently
            }
            """
        }
    }
}
