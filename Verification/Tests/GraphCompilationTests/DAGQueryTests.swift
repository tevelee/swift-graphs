import CompilationTesting
import CompletionTesting
import Foundation
import Testing

#if !CORE_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct DAGQueryTests {
        @Test func distanceQueriesOfferOneOfEachDAGFactory() async throws {
            let rows = ["allPairs.distanceRows("]
            #if FULL_COMPLETIONS
                let queries =
                    rows + [
                        "distanceMetrics.eccentricity(of: 0, ",
                        "distanceMetrics.eccentricities(",
                        "distanceMetrics.radius(",
                        "distanceMetrics.diameter(",
                    ]
            #else
                let queries = rows
            #endif
            for query in queries {
                let client = """
                    import Graphs
                    func plan(_ trips: WeightedGraph<Int, Int>) {
                        _ = trips.\(query)using: .1️⃣)
                    }
                    """
                let choices = try completions(in: client).filter { $0.baseName == "dag" }
                #expect(choices.map(\.name).sorted() == ["dag()", "dag(weight:)"])
                #expect(choices.allSatisfy { $0.documentation?.contains("acyclicView()") == true })
                await assertCompilation(message: query) {
                    client.replacingOccurrences(of: "trips.", with: "trips.acyclicView()?.")
                        .replacingOccurrences(of: "1️⃣", with: "dag().observing(.edgeExamined) { _ in }")
                } diagnostics: {
                    ""
                }
            }
        }
    }
#endif
