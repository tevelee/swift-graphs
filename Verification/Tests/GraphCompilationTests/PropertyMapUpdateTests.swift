import CompilationTesting
import CompletionTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct PropertyMapUpdateTests {
    @Test func infersDistanceTypeFromTheWriter() async {
        await assertCompilation {
            """
            import Graphs
            func check() {
                let routes = InlineGraph(edges: [(0, 1), (1, 2)])
                let hops = routes.makeVertexMap(default: nil).updating {
                    routes.shortestDistances(from: 0, storingIn: &$0, using: .bfs())
                }
                precondition(hops[2] == 2)
            }
            """
        } diagnostics: {
            ""
        }
    }

    @Test func onlyWritableMapsOfferUpdating() throws {
        for constraint in ["MutablePropertyMap", "PropertyMap", "IncidenceGraph"] {
            let client = """
                import Graphs
                func inspect<T: \(constraint)>(_ value: T) {
                    _ = value.1️⃣
                }
                """
            let choices = try completions(in: client).filter { $0.baseName == "updating" }
            #expect(choices.count == (constraint == "MutablePropertyMap" ? 1 : 0))
        }
    }
}
