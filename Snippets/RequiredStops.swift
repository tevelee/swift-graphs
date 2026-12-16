// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let routes = InlineGraph(edges: [
        ("Entrance", "Lift"), ("Entrance", "Stairs"),
        ("Lift", "Hall"), ("Stairs", "Hall"),
        ("Hall", "Gallery"), ("Gallery", "Hall"),
        ("Gallery", "Terrace"),
    ])
    let required = routes.dominatorTree(from: "Entrance")!
    print(required.parent(of: "Hall")!)  // Entrance
    print(required.isAncestor("Lift", of: "Gallery"))  // false

    let closed = required.subtree(rootedAt: "Hall")!
    print(Array(closed.vertices()))  // ["Hall", "Gallery", "Terrace"]
    // snippet.hide
    precondition(required.parent(of: "Hall") == "Entrance")
    precondition(!required.isAncestor("Lift", of: "Gallery"))
    precondition(Array(closed.vertices()) == ["Hall", "Gallery", "Terrace"])
#endif
