import Foundation
import GraphVerification
import Graphs
import Testing
import VerificationModel

@testable import GraphProbe

@Test(arguments: GraphProduct.allCases, ProductFactors.Access.allCases)
func allPairsOfSmallDirectedFactorsMatchTheProductDefinition(_ product: GraphProduct, _ leftAccess: ProductFactors.Access) throws {
    // All directed graphs on zero, one or two labeled vertices, with optional loops.
    var factors: [[[Int]]] = []
    for n in 0 ... 2 {
        for mask in 0 ..< (1 << (n * n)) {
            var rows = [[Int]](repeating: [], count: n)
            for a in 0 ..< n {
                for b in 0 ..< n where mask & (1 << (a * n + b)) != 0 { rows[a].append(b) }
            }
            factors.append(rows)
        }
    }
    for left in factors {
        for right in factors {
            for rightAccess in ProductFactors.Access.allCases {
                let input = ProductFactors(left: left, right: right, leftAccess: leftAccess, rightAccess: rightAccess)
                do {
                    try product.check(input, product.observe(input))
                } catch {
                    Issue.record("\(product) on \(input) failed with \(error)")
                    return
                }
            }
        }
    }
}

@Test func factorAccessSurvivesProductReplay() throws {
    struct Access: Decodable, Equatable {
        let leftAccess, rightAccess: String
    }
    func replay(_ text: String) throws -> Access {
        let input = try JSONDecoder().decode(ProductFactors.self, from: Data(text.utf8))
        return try JSONDecoder().decode(Access.self, from: JSONEncoder().encode(input))
    }

    let legacy = try replay(#"{"left":[[0]],"right":[[0]]}"#)
    #expect(legacy == Access(leftAccess: "stored", rightAccess: "singlePass"))
    let mirrored = try replay(#"{"left":[[0]],"right":[[0]],"leftAccess":"singlePass","rightAccess":"stored"}"#)
    #expect(mirrored == Access(leftAccess: "singlePass", rightAccess: "stored"))
}

@Test func singlePassFactorRowsAreIndependentAcrossQueries() {
    var graph = AdjacencyList()
    let v = graph.addVertex()
    graph.addEdge(from: v, to: v)
    let reads = ProductRowReads()
    let left = ProductCursorGraph(base: graph, side: "left", reads: reads)
    let right = ProductCursorGraph(base: graph, side: "right", reads: reads)

    for _ in 0 ..< 2 {
        let (counts, duplicates) = reads.inspect {
            [
                Array(left.outgoingEdges(of: v)).count,
                Array(right.outgoingEdges(of: v)).count,
                Array(left.incomingEdges(of: v)).count,
                Array(left.outgoingEdges(of: v)).count,
            ]
        }
        #expect(counts == [1, 1, 1, 0])
        #expect(duplicates == ["left outgoing"])
    }
    #expect(Array(left.outgoingEdges(of: v)).count == 1)
    #expect(Array(left.outgoingEdges(of: v)).count == 1)
}
