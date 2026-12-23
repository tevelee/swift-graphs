import Testing

@testable import Graphs

struct CoreTeamTests {
    @Test func smallGraphsStayOnTheCallingThread() {
        // Starting another core takes longer than all of these searches.
        #expect(coreCount(limit: nil, vertexCount: 0, edgeCount: 0) == 1)
        #expect(coreCount(limit: nil, vertexCount: 50, edgeCount: 200) == 1)
        #expect(coreCount(limit: 8, vertexCount: 50, edgeCount: 200) == 1)
    }

    @Test func largerGraphsUseMoreCoresUpToTheLimit() {
        #expect(coreCount(limit: nil, vertexCount: 100, edgeCount: 500) == 3)
        #expect(coreCount(limit: 2, vertexCount: 100, edgeCount: 500) == 2)
        #expect(coreCount(limit: 1, vertexCount: 100_000, edgeCount: 500_000) == 1)
        #expect(coreCount(limit: 8, vertexCount: 100_000, edgeCount: 500_000) == 8)
        #expect(coreCount(limit: nil, vertexCount: 1 << 30, edgeCount: 1 << 30) >= 64)
    }

    @Test(arguments: [1, 3, 64]) func rowsComeBackInOrder(size: Int) {
        let team = CoreTeam(size: size, cancellation: GraphCancellation(enabled: false)) { 0 }
        #expect(team.rows(for: 5 ..< 5) { _, index in index }?.isEmpty == true)
        #expect(team.rows(for: 5 ..< 300) { _, index in index * 2 } == (5 ..< 300).map { $0 * 2 })
    }

    @Test func aMissingRowLeavesNoRows() {
        let team = CoreTeam(size: 4, cancellation: GraphCancellation(enabled: false)) { 0 }
        #expect(team.rows(for: 0 ..< 100) { _, index in index == 70 ? nil : index } == nil)
    }

    @Test func aTeamKeepsItsWorkspaces() {
        // One core counts every row it has computed so far, also across two calls.
        let team = CoreTeam(size: 1, cancellation: GraphCancellation(enabled: false)) { 0 }
        func count(_ total: inout Int, _: Int) -> Int? {
            total += 1
            return total
        }
        #expect(team.rows(for: 0 ..< 3, compute: count) == [1, 2, 3])
        #expect(team.rows(for: 3 ..< 5, compute: count) == [4, 5])
    }

    @Test func copiesHaveTheirOwnStorage() {
        let shared = [1, 2, 3]
        let copy = shared.separateCopy()
        #expect(copy == shared)
        let sameStorage = shared.withUnsafeBufferPointer { a in copy.withUnsafeBufferPointer { b in a.baseAddress == b.baseAddress } }
        #expect(!sameStorage)
    }
}
