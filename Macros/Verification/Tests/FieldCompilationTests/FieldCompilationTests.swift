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
                @EdgeField public var minutes: UInt = 1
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
                               ╰─ error: Provide a default value for field 'minutes' of type 'UInt'. (from macro 'EdgeField ')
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
                                 ╰─ error: Declare an explicit type for field 'city'. (from macro 'VertexField ')
                                 ╰─ error: extensions must not contain stored properties
            }
            """
        }
    }

    @Test func immutableField() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public let minutes: UInt = 1
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public let minutes: UInt = 1
                                  ˄
                                  ╰─ error: Field 'minutes' needs a setter. Declare it with 'var'. (from macro 'EdgeField ')
                                  ╰─ note: Replace 'let' with 'var'
                                  ╰─ fix-it: var
                                      ˄
                                      ╰─ error: extensions must not contain stored properties
            }
            """
        }
    }
}
