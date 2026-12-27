import Graphs
import Testing

struct SavedPartnerMapTests {
    private func partners<Vertex>(of roster: [Vertex], in matching: some PropertyMap<Vertex, Vertex?>) -> [Vertex?] {
        roster.map(matching)
    }

    @Test func aNilPartnerIsDifferentFromNoPartner() {
        struct Link {}
        let matching = GeneralMatchingResult<Int?, Link>(vertices: [nil, 1, 2], pairs: [(nil, 1, Link())])
        let roster: [Int?] = [1, nil, 2, 3, 1]
        let expected: [Int??] = [.some(nil), .some(1), nil, nil, .some(nil)]
        #expect(partners(of: roster, in: matching) == expected)
        #expect(matching[1] == .some(nil))
        #expect(matching.isUnmatched(2))
        #expect(!matching.isUnmatched(3))
    }

    @Test func theSameAssignmentAnswersWorkerAndShiftQueries() throws {
        let input = InlineGraph(vertices: ["Ada", "Ben", "Cy", "AM", "PM"], edges: [("AM", "Ben"), ("Ada", "PM"), ("Cy", "PM")])
        let jobs = try #require(input.bipartiteView { $0 == "AM" || $0 == "PM" ? .right : .left })
        let selected = [SimpleEdge(source: "AM", destination: "Ben"), SimpleEdge(source: "Ada", destination: "PM")]
        let matching = try #require(MatchingResult(matchingEdges: selected, in: jobs))
        let workers = ["Cy", "Ben", "Ada"]
        #expect(partners(of: workers, in: matching) == [nil, "AM", "PM"])
        #expect(["AM", "PM"].map(matching) == ["Ben", "Ada"])
        #expect(matching["Ben"] == matching.partner(of: "Ben"))
        #expect(matching["outside"] == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func aSavedMatchingAndAWritableMapAgreeOnOptionalVertices() throws {
            let roster: [Int?] = [nil, 1, 2]
            let input = InlineGraph(vertices: roster, edges: [(Int?.none, Int?.some(1))])
            let jobs = try #require(input.bipartiteView { $0 == 1 ? .right : .left })
            let matching = jobs.maximumMatching()
            var written = DictionaryPropertyMap<Int?, Int??>(defaultValue: .some(99))
            let count = jobs.maximumMatching(storingPartnersIn: &written)
            #expect(count == 1)
            #expect(roster.map(matching) == [.some(1), .some(nil), nil])
            #expect(roster.map(matching) == roster.map(written))
        }
    #endif
}
