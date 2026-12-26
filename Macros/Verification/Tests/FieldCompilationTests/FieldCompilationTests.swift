import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct FieldCompilationTests {
    @Test func validFields() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt = 1
            }
            extension VertexPropertyValues {
                @VertexField var city: String = ""
            }
            """
        } diagnostics: { "" }
    }

    @Test func missingDefault() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt
                ˄
                ╰─ error: Declare one property with an explicit type and default, such as var minutes: UInt = 1 (from macro 'EdgeField ')
                               ˄
                               ╰─ error: extensions must not contain stored properties
            }
            """
        }
    }

    @Test func missingType() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension VertexPropertyValues {
                @VertexField var city = ""
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension VertexPropertyValues {
                @VertexField var city = ""
                ˄
                ╰─ error: Declare one property with an explicit type and default, such as var minutes: UInt = 1 (from macro 'VertexField ')
                                 ˄
                                 ╰─ error: extensions must not contain stored properties
            }
            """
        }
    }
}
