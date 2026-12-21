let links = WeightedGraph<String, Double> {
    ("A", "B", 1.0)
    ("A", "C", 3.0)
    ("B", "A", 1.0)
    ("C", "A", 1.0)
}

let ranks = links.centrality(using: .pageRank(maxIterations: 1).weighted(by: .value)).values
// B receives a quarter of A's initial mass, plus teleportation.
let expectedB = 0.05 + 0.85 / 12
precondition(abs(ranks["B", default: 0] - expectedB) < 1e-12)

let scores = links.centrality(using: .eigenvector(maxIterations: 1).weighted(by: .value)).values
precondition(scores["C"] == 1)
