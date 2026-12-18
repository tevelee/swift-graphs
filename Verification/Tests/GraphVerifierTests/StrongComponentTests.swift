import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

@Test func singlePassStrongComponentsRequireCorrectGroupsOrderAndEvents() throws {
    let input = Input(
        count: 4,
        edges: [(0, 1), (1, 0), (1, 2), (1, 2), (2, 2)].map { Arc(source: $0.0, target: $0.1, weight: 1, capacity: 1) },
        order: [1, 0, 2, 3],
        source: nil,
        target: nil,
        parameter: 0
    )
    let sinkFirst = [[2], [0, 1], [3]]
    let sourceFirst = [[3], [1, 0], [2]]
    var valid = StrongComponentTrace()
    valid.tarjan = .init(sinkFirst, events: sinkFirst)
    valid.stream = valid.tarjan
    valid.kosaraju = .init(sourceFirst, events: sourceFirst)
    valid.eventCounts = [0, 1, 2, 3]

    func check(_ modify: (inout StrongComponentTrace) -> Void) throws -> VerificationEngine.Issue? {
        var trace = valid
        modify(&trace)
        return violation("strongComponents/singlePass", input, try JSON(encoding: trace))
    }
    #expect(try check { _ in } == nil)
    #expect(try check { $0.rereads = ["stream outgoing 3"] } != nil)
    #expect(try check { $0.eventCounts = [0, 2, 2, 3] } != nil)
    #expect(
        try check {
            $0.tarjan = valid.kosaraju
            $0.stream = valid.kosaraju
        } != nil
    )
    let otherOrder = [[3], [2], [0, 1]]
    #expect(try check { $0.stream = .init(otherOrder, events: otherOrder) } != nil)
    for run in [\StrongComponentTrace.tarjan, \.stream, \.kosaraju] {
        #expect(try check { $0[keyPath: run].events = [] } != nil)
        for invalid in [[[2], [0, 1]], [[2], [0, 1], [3, 3]], [[0, 1, 2], [3]]] {
            #expect(try check { $0[keyPath: run] = .init(invalid, events: invalid) } != nil)
        }
    }
}
