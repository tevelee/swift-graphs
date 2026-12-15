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

    let visitOrder = network.orderVertices(
        using: .sorted { priority[$0, default: 0] > priority[$1, default: 0] }
    )
    let groups = network.detectCommunities(
        using: .louvain().ordered(using: .largestDegreeFirst()).weighted(by: .edge { _ in 1.0 })
    )
    let sides = network.bipartiteView { $0 == a || $0 == c ? .left : .right }

    let tree = network.isTree(
        using: .composite(connectedAlgorithm: .bfs(), cyclicAlgorithm: .unionFind())
    )
    print(tree)  // true
    // snippet.hide
    precondition(byPriority.isProper && byPriority.colorCount == 3)
    precondition(byDegree.isProper && byDegree.colorCount == 2)
    precondition(visitOrder.orderedVertices == [a, d, b, c])
    precondition(groups.communities.flatMap { $0 }.count == 4)
    precondition(sides?.leftPartition().count == 2)
    precondition(tree)
#else
    print("Run swift run --traits Analysis StrategyChoices")
#endif
