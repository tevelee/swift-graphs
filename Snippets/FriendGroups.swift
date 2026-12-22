// snippet.hide
#if compiler(<6.2) || Analysis
    // snippet.show
    import Graphs

    let friends = InlineGraph(edges: [
        ("Ana", "Ben"), ("Ana", "Cleo"), ("Ana", "Dan"), ("Ben", "Cleo"), ("Ben", "Dan"), ("Cleo", "Dan"),
        ("Dan", "Eva"), ("Dan", "Finn"), ("Dan", "Gus"), ("Dan", "Hana"),
    ])

    // Dan has the most friends, but four people form the inner circle.
    let cores = friends.coreNumbers()
    print(cores.vertices(atLeast: 3))  // ["Ana", "Ben", "Cleo", "Dan"]

    // Ana's friends all know each other. Few of Dan's friends do.
    let triangles = friends.triangles()
    print(triangles.count, triangles.clustering(of: "Ana"), triangles.clustering(of: "Dan"))  // 4 1.0 0.14285714285714285
    // snippet.hide
    precondition(cores.vertices(atLeast: 3) == ["Ana", "Ben", "Cleo", "Dan"] && cores.maximum == 3)
    precondition(triangles.count == 4 && triangles.clustering(of: "Ana") == 1 && triangles.clustering(of: "Dan") == 3.0 / 21)
#endif
