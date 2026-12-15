import Graphs

let links = WeightedGraph<String, Int> {
    ("A", "B", 3)
    ("A", "C", 5)
    ("B", "D", 2)
    ("B", "E", 4)
    ("E", "F", 6)
    ("C", "G", 1)
}

if let tree = links.undirected().rooted(at: "A") {
    let cable = tree.subtreeValues(
        initial: { _ in 0 },
        combining: { total, edge, child in
            total += tree[edge] + child
        }
    )
    print(cable["B"]!)  // 12
    print(tree.heights()["B"]!)  // 2

    let totals = tree.distanceSums()
    let best = totals.min { $0.value < $1.value }!
    print(best.key, best.value)  // B 10
    // snippet.hide
    precondition(cable["B"] == 12 && cable["A"] == 21)
    precondition(tree.heights()["B"] == 2)
    precondition(best.key == "B" && best.value == 10)
} else {
    preconditionFailure("Expected a connected tree")
}
