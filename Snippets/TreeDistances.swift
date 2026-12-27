import Graphs

let links = WeightedGraph<String, Int> {
    ("A", "B", 3)
    ("A", "C", 5)
    ("B", "D", 2)
    ("B", "E", 4)
    ("E", "F", 6)
    ("C", "G", 1)
}

if let network = links.undirected().tree(), let tree = network.rooted(at: "A") {
    let cable = tree.subtreeValues(
        initial: { _ in 0 },
        combining: { total, edge, child in
            total += tree[edge] + child
        }
    )
    print(cable["B"]!)  // 12
    print(tree.heights()["B"]!)  // 2

    let totals = network.distanceSums()
    let best = totals.min { $0.value < $1.value }!
    print(best.key, best.value)  // B 10

    let hops = network.eccentricities()
    print(hops.radius!)  // 3
    print(hops.center.sorted())  // ["A", "B"]
    print(hops.diameter!)  // 5
    print(hops.periphery.sorted())  // ["F", "G"]

    let farthest = network.rerootedValues(
        initial: { _ in 0 },
        combining: max,
        across: { length, edge in
            length + network[edge]
        }
    )
    print(farthest["B"]!)  // 10
    // snippet.hide
    precondition(hops.radius == .finite(3) && hops.diameter == .finite(5))
    precondition(hops.center == ["A", "B"] && hops.periphery == ["F", "G"])
    precondition(farthest == ["A": 13, "B": 10, "C": 18, "D": 12, "E": 13, "F": 19, "G": 19])
    precondition(cable["B"] == 12 && cable["A"] == 21)
    precondition(tree.heights()["B"] == 2)
    precondition(best.key == "B" && best.value == 10)
    // snippet.show
}
// snippet.hide
else {
    preconditionFailure("Expected a connected tree")
}
