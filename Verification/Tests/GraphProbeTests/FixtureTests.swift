import Testing
import VerificationModel

@testable import GraphProbe

@Test(arguments: [0, 1, 4])
func inputKeepsIsolatedVertices(_ count: Int) throws {
    let input = Input(count: count, edges: [], order: Array(0 ..< count), source: nil, target: nil, parameter: 0)
    let fixture = try Fixture(input)
    #expect(fixture.graph.vertexCount == count)
    #expect(fixture.vertices.map(fixture.vertex) == Array(0 ..< count))
}

@Test func inputRetainsParallelEdgeIdentity() throws {
    let arc = Arc(source: 1, target: 0, weight: 3, capacity: 1)
    let fixture = try Fixture(Input(count: 2, edges: [arc, arc], order: [0, 1], source: 1, target: 0, parameter: 0))
    #expect(fixture.edges.map(fixture.edge) == [0, 1])
}
