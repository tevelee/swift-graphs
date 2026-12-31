import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct PathVerificationCompletionTests {
    @Test func onlyEquatableEdgesOfferPathVerification() throws {
        for equatable in [false, true] {
            let code = """
                func check<E\(equatable ? ": Equatable" : "")>(_ route: GraphPath<Int, E>) {
                    _ = route.1️⃣
                }
                """
            let choices = try completions(in: code).filter { $0.module == "Graphs" && $0.baseName == "verify" }
            #expect(choices.map(\.name) == (equatable ? ["verify(in:)"] : []))
        }
    }
}
