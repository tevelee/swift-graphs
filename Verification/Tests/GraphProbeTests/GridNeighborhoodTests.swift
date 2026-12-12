import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe

@Test func allSmallGridNeighborhoods() {
    let moves = Movement.allCases
    for mask in 0 ..< (1 << moves.count) {
        let directions = moves.indices.filter { mask & (1 << $0) != 0 }.map { moves[$0] }
        for width in 0 ... 2 {
            for height in 0 ... 2 {
                for x in -1 ... width {
                    for y in -1 ... height {
                        let query = GridQuery(width: width, height: height, directions: directions, cell: Cell(x, y))
                        for operation in NeighborhoodQuery.allCases {
                            let expected = operation.expected(query)
                            let actual = operation.observe(query)
                            if actual != expected {
                                Issue.record("\(operation.id) \(query) expected \(expected), got \(actual)")
                                return
                            }
                        }
                    }
                }
            }
        }
    }
}
