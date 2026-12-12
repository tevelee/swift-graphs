import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe

@Test(arguments: GraphProduct.allCases, ProductFactors.Access.allCases)
func allPairsOfSmallDirectedFactorsMatchTheProductDefinition(_ product: GraphProduct, _ access: ProductFactors.Access) throws {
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
            let input = ProductFactors(left: left, right: right, rightAccess: access)
            do {
                try product.check(input, product.observe(input))
            } catch {
                Issue.record("\(product) on \(input) failed with \(error)")
                return
            }
        }
    }
}
