import Testing

@testable import LANParty

@Test func partyIncludesTrianglesInsideLargerGroups() throws {
    let result = try LANParty.solve(LANParty.demo)
    #expect(result.triangles == 4)
    #expect(result.password == "ax,by,cz,ta")
}

@Test func sharedTriangleCountsOnceAndTiesAreStable() throws {
    // Two groups of four share the triangle ta-bb-cc.
    let links = ["ta-bb", "cc-ta", "bb-cc", "ee-ta", "ee-bb", "ee-cc", "ta-dd", "bb-dd", "cc-dd"]
    for order in [links, Array(links.reversed())] {
        let result = try LANParty.solve(order.joined(separator: "\r\n"))
        #expect(result.triangles == 5)
        #expect(result.password == "bb,cc,dd,ta")
    }
}

@Test func repeatedLinksAndMultipleTNamesDoNotMultiplyTriangles() throws {
    let result = try LANParty.solve("ta-tb\ntb-tc\ntc-ta\ntb-ta\nta-tb\naa-ab\nab-ac\nac-aa\n")
    #expect(result.triangles == 1)
    #expect(result.password == "aa,ab,ac")
}

@Test func invalidNetworkIsRejected() {
    for input in ["", "aa-bb\ninvalid", "aa-", "aa-bb-cc", "aa-aa"] {
        #expect(throws: LANParty.InputError.self) { try LANParty.solve(input) }
    }
}
