import Graphs

/// Visits the discovered vertex with the smallest priority next.
struct PrioritySearch<Graph: IncidenceGraph, Priority: Comparable>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    typealias Vertex = Graph.VertexDescriptor

    enum Event {
        case vertexDiscovered(Vertex)
        case vertexExamined(Vertex)
    }

    let priority: (Vertex, Graph) -> Priority

    func search(from source: Vertex, in graph: Graph, observation: AlgorithmObservation<Event>?) -> AnySequence<Vertex> {
        AnySequence { () -> AnyIterator<Vertex> in
            // Created here, so that every loop over the sequence starts a new search.
            var discovered: Set = [source]
            var waiting = [(vertex: source, priority: priority(source, graph))]

            return AnyIterator {
                guard let next = waiting.indices.min(by: { waiting[$0].priority < waiting[$1].priority }) else { return nil }
                let vertex = waiting.remove(at: next).vertex
                observation?.receive(.vertexExamined(vertex))

                for edge in graph.outgoingEdges(of: vertex) {
                    guard let neighbor = graph.destination(of: edge), discovered.insert(neighbor).inserted else { continue }
                    waiting.append((neighbor, priority(neighbor, graph)))
                    observation?.receive(.vertexDiscovered(neighbor))
                }
                return vertex
            }
        }
    }
}

let network = InlineGraph(edges: [
    ("Center", "Harbor"), ("Center", "Airport"),
    ("Airport", "Cargo"), ("Airport", "Terminal"),
])

// Visit the stops with the most connections first.
let visits = network.search(from: "Center", using: PrioritySearch { stop, network in -network.outDegree(of: stop) })
for stop in visits { print(stop) }  // Center, Airport, Harbor, Cargo, Terminal
// snippet.hide
precondition(Array(visits) == ["Center", "Airport", "Harbor", "Cargo", "Terminal"])
