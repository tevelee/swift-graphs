import Testing

@testable import ShiftPlanner
@testable import TrailMap

@Test func routeAroundWalls() throws {
    let result = try TrailMap.solve(["S#E", "..."])
    #expect(result == ["S#E", "***", "4 steps"])
    #expect(try TrailMap.solve(["S#E", "."]) == ["No route"])
    #expect(throws: TrailMap.MapError.self) { try TrailMap.solve(["S.S"]) }
}

@Test func assignmentsRespectAbsencesAndCosts() {
    #expect(ShiftPlanner.schedule(absent: []) == ["Morning — Ben", "Evening — Ada", "Total cost 3"])
    #expect(ShiftPlanner.schedule(absent: ["Ben"]) == ["Morning — Ada", "Evening — unfilled", "Total cost 1"])
    #expect(ShiftPlanner.schedule(absent: ["Ben", "Ada"]) == ["Morning — unfilled", "Evening — unfilled", "Total cost 0"])
}
