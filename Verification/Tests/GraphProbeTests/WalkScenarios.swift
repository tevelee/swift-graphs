import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

func walkInput(_ pairs: [(Int, Int)], order: [Int] = [2, 1, 0]) -> Input {
    let edges = pairs.map { Arc(source: $0.0, target: $0.1, weight: 1, capacity: 1) }
    return Input(count: order.count, edges: edges, order: order, source: nil, target: nil, parameter: 0)
}

func checkThreeVertexWalks(_ id: String, workerID: String? = nil) throws {
    let scenario = try #require(try ScenarioRegistry(graphScenarios())[id])
    let worker = try graphWorkers().operation(workerID ?? id)
    func check(_ input: Input) throws {
        let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(input)))
        let issue = try scenario.violation(json(input), output)
        try #require(issue == nil, "Input \(input), output \(output)")
    }
    try check(walkInput([], order: []))
    try check(walkInput([], order: [0]))
    try check(walkInput([(0, 0)], order: [0]))
    for mask in 0 ..< 512 {
        var pairs: [(Int, Int)] = []
        for bit in 0 ..< 9 where mask & (1 << bit) != 0 {
            let pair = (bit / 3, bit % 3)
            pairs.append(pair)
            if bit % 3 == 1 { pairs.append(pair) }
        }
        try check(walkInput(pairs))
    }
}
