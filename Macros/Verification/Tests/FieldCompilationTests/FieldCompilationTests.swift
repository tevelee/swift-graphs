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
        } diagnostics: {
            ""
        }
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
                                 ╰─ note: Insert ': String'
                                 ╰─ fix-it: city: String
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

    @Test func optionalDefault() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public var fare: UInt? // cents
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public var fare: UInt? // cents
                                      ˄
                                      ╰─ error: Provide a default value for field 'fare' of type 'UInt?'. (from macro 'EdgeField ')
                                      ╰─ note: Use 'nil' as the default value
                                      ╰─ fix-it: fare: UInt? = nil
                                      ╰─ error: extensions must not contain stored properties
            }
            """
        }
    }

    @Test func computedProperty() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension VertexPropertyValues {
                @VertexField public var city: String { "Paris" }
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension VertexPropertyValues {
                @VertexField public var city: String { "Paris" }
                ˄
                ╰─ error: 'city' already has accessors. Remove the field macro or replace the accessor block with a default value. (from macro 'VertexField ')
                ╰─ note: Remove '@VertexField'
            }
            """
        }
    }

    @Test func wrongFieldMacro() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @VertexField public var minutes: UInt = 1
            }
            extension Graphs.VertexPropertyValues {
                @GraphFields.EdgeField var station: String = ""
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @VertexField public var minutes: UInt = 1
                ˄
                ╰─ error: Use '@EdgeField' for fields in 'EdgePropertyValues'. (from macro 'VertexField ')
                ╰─ note: Replace '@VertexField' with '@EdgeField'
                ╰─ fix-it: EdgeField
            }
            extension Graphs.VertexPropertyValues {
                @GraphFields.EdgeField var station: String = ""
                ˄
                ╰─ error: Use '@VertexField' for fields in 'Graphs.VertexPropertyValues'. (from macro 'GraphFields.EdgeField ')
                ╰─ note: Replace '@EdgeField' with '@VertexField'
                ╰─ fix-it: VertexField
            }
            """
        }
    }

    @Test func literalTypes() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public var `class` /* local */ = false
                @EdgeField var minutes = 1
                @EdgeField var rate = 0.5
            }
            """
        } diagnostics: {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public var `class` /* local */ = false
                                      ˄
                                      ╰─ error: Declare an explicit type for field '`class`'. (from macro 'EdgeField ')
                                      ╰─ note: Insert ': Bool'
                                      ╰─ fix-it: `class`: Bool
                                      ╰─ error: extensions must not contain stored properties
                @EdgeField var minutes = 1
                               ˄
                               ╰─ error: Declare an explicit type for field 'minutes'. (from macro 'EdgeField ')
                               ╰─ note: Insert ': Int'
                               ╰─ fix-it: minutes: Int
                               ╰─ error: extensions must not contain stored properties
                @EdgeField var rate = 0.5
                               ˄
                               ╰─ error: Declare an explicit type for field 'rate'. (from macro 'EdgeField ')
                               ╰─ note: Insert ': Double'
                               ╰─ fix-it: rate: Double
                               ╰─ error: extensions must not contain stored properties
            }
            """
        }
    }

    @Test func correctedFields() async {
        await assertCompilation {
            """
            import Graphs
            import GraphFields
            extension EdgePropertyValues {
                @EdgeField public var fare: UInt? = nil // cents
                @EdgeField public var `class`: Bool /* local */ = false
                @EdgeField var minutes: Int = 1
                @EdgeField var rate: Double = 0.5
            }
            extension Graphs.VertexPropertyValues {
                @GraphFields.VertexField var station: String = ""
                public var city: String { "Paris" }
            }
            """
        } diagnostics: {
            ""
        }
    }
}
