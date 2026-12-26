import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct SequenceDiagnosticTests {
    @Test func genericMapsAndSavedReferences() async {
        await assertCompilation {
            """
            import Graphs
            func run<M: PropertyMap>(_ keys: [M.Key], costs: M) where M.Value: Comparable {
                let minimum: (M) -> M.Key? = keys.min(by:)
                let maximum: (M) -> M.Key? = keys.max(by:)
                _ = (minimum(costs), maximum(costs))
            }
            func select<M: PropertyMap>(_ keys: [M.Key], included: M) where M.Value == Bool {
                let filter: (M) -> [M.Key] = keys.filter
                _ = filter(included)
            }
            """
        } diagnostics: {
            ""
        }
    }

    @Test func filterClosure() async {
        await assertCompilation {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.filter { $0.missingProperty }
            """
        } diagnostics: {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.filter { $0.missingProperty }
                                             ˄
                                             ╰─ error: value of type 'Int' has no member 'missingProperty'
            """
        }
    }

    @Test func minClosure() async {
        await assertCompilation {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.min { $0.missingProperty < $1 }
            """
        } diagnostics: {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.min { $0.missingProperty < $1 }
                                          ˄
                                          ╰─ error: value of type 'Int' has no member 'missingProperty'
            """
        }
    }

    @Test func maxClosure() async {
        await assertCompilation {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.max { $0.missingProperty < $1 }
            """
        } diagnostics: {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.max { $0.missingProperty < $1 }
                                          ˄
                                          ╰─ error: value of type 'Int' has no member 'missingProperty'
            """
        }
    }
}
