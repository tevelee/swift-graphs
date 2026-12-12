import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe

@Test func allBoundedFamilyQueriesAgreeWithTheMaterializedEdges() throws {
    for family in GraphFamily.allCases {
        let partitions: [Int?] = family == .completeBipartite ? (0 ... 8).map { $0 } : [nil]
        for size in family.sizes {
            for right in partitions {
                let count = family.vertexCount(size: size, right: right)
                for vertex in -1 ... count {
                    let query = FamilyQuery(family, size: size, right: right, vertex: vertex)
                    do {
                        try query.check(query.observe())
                    } catch {
                        Issue.record("\(query) failed with \(error)")
                        return
                    }
                }
            }
        }
    }
}
