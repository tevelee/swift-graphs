import VerificationEngine
import VerificationModel

/// Compare the complete iteration history against a small dense matrix.
/// Rows are destinations. Accumulate parallel strengths before multiplying,
/// and use the raw product's maximum as the shift before normalizing once.
func checkEigenvector(_ g: Input, _ strategy: String, _ steps: [[Double]]) throws {
    let iterations = g.count > 1 ? 4 : 0
    try require(steps.count == iterations + 1, "incorrect eigenvector trace length", iterations + 1, steps.count)
    var matrix = Array(repeating: Array(repeating: 0.0, count: g.count), count: g.count)
    for edge in g.edges {
        if strategy == "reversed" {
            matrix[edge.source][edge.target] += 1
        } else {
            matrix[edge.target][edge.source] += strategy == "weighted" ? Double(edge.weight) : 1
        }
    }

    var expected = Array(repeating: 1.0, count: g.count)
    for (index, actual) in steps.enumerated() {
        try require(actual.count == g.count && actual.allSatisfy(\.isFinite), "missing or nonfinite score", g.count, actual)
        if index < iterations {
            let product = matrix.map { row in zip(row, expected).reduce(0.0) { $0 + $1.0 * $1.1 } }
            let shift = product.max() ?? 0
            let shifted = g.vertices.map { product[$0] > 0 ? product[$0] + shift * expected[$0] : 0 }
            let largest = shifted.max() ?? 0
            expected = largest == 0 ? shifted : shifted.map { $0 / largest }
        }
        for vertex in g.vertices {
            try require(
                approximately(expected[vertex], actual[vertex]),
                "incorrect eigenvector score",
                expected[vertex],
                actual[vertex],
                ["vertex": json(vertex), "step": json(index), "returned": json(index == iterations)]
            )
        }
    }
}
