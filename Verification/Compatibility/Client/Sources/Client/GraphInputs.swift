import Graphs

/// Literal calls and typed initializer references still work when inputs accept any sequence.
func graphInputs() {
    typealias Line = InlineGraph<Int, SimpleEdge<Int>>
    let pairs: ([(source: Int, destination: Int)]) -> Line = Line.init(edges:)
    let edges: ([SimpleEdge<Int>]) -> Line = Line.init(edges:)
    let literal = InlineGraph(edges: [(source: 1, destination: 2)])
    precondition(Array(literal.vertices()) == [1, 2])
    precondition(pairs([(1, 2)]).edgeCount == 1)
    precondition(edges([SimpleEdge(source: 1, destination: 2)]).edgeCount == 1)
    precondition(Line(edges: []).edgeCount == 0)

    let fromPairs: ([Int], [(Int, Int)]) -> Line = Line.init(vertices:edges:)
    var line = fromPairs([3], [(1, 2)])
    let added = line.addEdge(SimpleEdge(source: 1, destination: 2))
    precondition(Array(line.vertices()) == [3, 1, 2])
    precondition(line.contains(edge: added) && line.edgeCount == 2)
    line.remove(edge: added)
    precondition(line.edgeCount == 0)
    precondition(Line(vertices: [3], edges: []).vertexCount == 1)

    typealias Network = WeightedGraph<Int, Int>
    let build: ([Int], () -> [(Int, Int, Int)]) -> Network = Network.init(vertices:edges:)
    let network = build([3]) { [(1, 2, 5)] }
    precondition(Array(network.vertices()) == [3, 1, 2])
    let inferred = WeightedGraph { (1, 2, 5) }
    precondition(inferred.edges().map { inferred[$0] } == [5])
    print("Verified \(#function)")
}
