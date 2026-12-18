import Graphs
import VerificationModel

private final class OrderingInput: BidirectionalGraph, VertexListGraph {
    let input: Input
    var listings = 0
    var incoming: [Int]
    var outgoing: [Int]

    init(_ input: Input) {
        self.input = input
        incoming = Array(repeating: 0, count: input.count)
        outgoing = incoming
    }

    var reads: [Int] { [listings] + incoming + outgoing }
    var vertexCount: Int { input.count }

    func vertices() -> AnyIterator<Int> {
        listings += 1
        let listing = input.order.indices.sorted { input.order[$0] < input.order[$1] }
        return AnyIterator((listings == 1 ? listing : []).makeIterator())
    }

    // The default degree accessors count these same rows.
    func incomingEdges(of vertex: Int) -> [Int] {
        incoming[vertex] += 1
        return incoming[vertex] == 1 ? input.edges.indices.filter { input.edges[$0].target == vertex } : []
    }

    func outgoingEdges(of vertex: Int) -> [Int] {
        outgoing[vertex] += 1
        return outgoing[vertex] == 1 ? input.edges.indices.filter { input.edges[$0].source == vertex } : []
    }

    func source(of edge: Int) -> Int? { input.edges[edge].source }
    func destination(of edge: Int) -> Int? { input.edges[edge].target }
}

extension Fixture {
    func orderedColoring(_ strategy: String) throws -> OrderedColoring {
        func run(_ ordering: some VertexOrderingAlgorithm<OrderingInput>) -> OrderedColoring {
            let standalone = OrderingInput(input)
            let order = standalone.orderVertices(using: ordering).orderedVertices
            let client = OrderingInput(input)
            var assigned: [Int] = []
            var examined: [Int] = []
            let result = client.colorGraph(
                using: .greedy().ordered(using: ordering).observing { event in
                    switch event {
                        case .colorAssigned(let vertex, _): assigned.append(vertex)
                        case .edgeExamined(let edge): examined.append(edge)
                        default: break
                    }
                }
            )
            return OrderedColoring(
                order: order,
                assigned: assigned,
                examined: examined,
                colors: input.order.indices.map(result.color(for:)),
                count: result.colorCount,
                proper: result.isProper,
                orderReads: standalone.reads,
                colorReads: client.reads
            )
        }

        switch strategy {
            case "sorted": return run(.sorted(by: <))
            case "largestDegreeFirst": return run(.largestDegreeFirst())
            case "smallestLast": return run(.smallestLastVertex())
            case "reverseCuthillMcKee": return run(.reverseCuthillMcKee())
            default: throw ProbeError.unknownOperation(strategy)
        }
    }
}
