// snippet.hide
#if compiler(<6.2) || Analysis
    // snippet.show
    import Graphs

    var network = AdjacencyList()
    let a = network.addVertex()
    let b = network.addVertex()
    let c = network.addVertex()
    let d = network.addVertex()
    network.addEdge(from: a, to: b)
    network.addEdge(from: b, to: c)
    network.addEdge(from: c, to: d)

    let priority = [a: 4, b: 2, c: 1, d: 3]
    let byPriority = network.colorGraph(
        using: .greedy().ordered { priority[$0, default: 0] > priority[$1, default: 0] }
    )
    let byDegree = network.colorGraph(
        using: .greedy().ordered(using: .largestDegreeFirst())
    )
    print(byPriority.colorCount, byDegree.colorCount)  // 3 2

    let tree = network.isTree(
        using: .composite(connectedAlgorithm: .bfs(), cyclicAlgorithm: .unionFind())
    )
    print(tree)  // true
    // snippet.hide
    precondition(byPriority.isProper && byPriority.colorCount == 3)
    precondition(byDegree.isProper && byDegree.colorCount == 2)
    precondition(tree)
#else
    print("Run swift run --traits Analysis StrategyChoices")
#endif
