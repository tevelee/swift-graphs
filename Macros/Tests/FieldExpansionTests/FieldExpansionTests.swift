import MacroTesting
import Testing

@testable import FieldMacros

@Suite(.macros([EdgeFieldMacro.self, VertexFieldMacro.self], record: .never))
struct FieldExpansionTests {
    @Test func edgeFieldsUseSeparateKeys() {
        assertMacro {
            """
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt = 1
                @EdgeField var fare: UInt = 2
            }
            """
        } expansion: {
            """
            extension EdgePropertyValues {
                var minutes: UInt {
                    get {
                        self[GraphKey_minutes.self]
                    }
                    set {
                        self[GraphKey_minutes.self] = newValue
                    }
                }

                private enum GraphKey_minutes: Graphs.EdgeProperty {
                    static let defaultValue: UInt = 1
                }
                var fare: UInt {
                    get {
                        self[GraphKey_fare.self]
                    }
                    set {
                        self[GraphKey_fare.self] = newValue
                    }
                }

                private enum GraphKey_fare: Graphs.EdgeProperty {
                    static let defaultValue: UInt = 2
                }
            }
            """
        }
    }

    @Test func escapedVertexFieldName() {
        assertMacro {
            """
            extension VertexPropertyValues {
                @VertexField public var `class`: Set<String> = ["local"]
            }
            """
        } expansion: {
            """
            extension VertexPropertyValues {
                public var `class`: Set<String> {
                    get {
                        self[GraphKey_class.self]
                    }
                    set {
                        self[GraphKey_class.self] = newValue
                    }
                }

                private enum GraphKey_class: Graphs.VertexProperty {
                    static let defaultValue: Set<String> = ["local"]
                }
            }
            """
        }
    }

    @Test func computedFieldIsDiagnosedOnce() {
        assertMacro {
            """
            extension VertexPropertyValues {
                @VertexField public var city: String { "Paris" }
            }
            """
        } diagnostics: {
            """
            extension VertexPropertyValues {
                @VertexField public var city: String { "Paris" }
                ┬───────────
                ╰─ 🛑 'city' already has accessors. Remove the field macro or replace the accessor block with a default value.
                   ✏️ Remove '@VertexField'
            }
            """
        } fixes: {
            """
            extension VertexPropertyValues {
                public var city: String { "Paris" }
            }
            """
        } expansion: {
            """
            extension VertexPropertyValues {
                public var city: String { "Paris" }
            }
            """
        }
    }

    @Test func missingDefaultIsDiagnosedOnce() {
        assertMacro {
            """
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt
            }
            """
        } diagnostics: {
            """
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt
                               ┬──────
                               ╰─ 🛑 Provide a default value for field 'minutes' of type 'UInt'.
            }
            """
        }
    }

    @Test func missingType() {
        assertMacro {
            """
            extension VertexPropertyValues {
                @VertexField var city = "Paris"
            }
            """
        } diagnostics: {
            """
            extension VertexPropertyValues {
                @VertexField var city = "Paris"
                                 ┬───
                                 ╰─ 🛑 Declare an explicit type for field 'city'.
                                    ✏️ Insert ': String'
            }
            """
        } fixes: {
            """
            extension VertexPropertyValues {
                @VertexField var city: String = "Paris"
            }
            """
        } expansion: {
            """
            extension VertexPropertyValues {
                var city: String {
                    get {
                        self[GraphKey_city.self]
                    }
                    set {
                        self[GraphKey_city.self] = newValue
                    }
                }

                private enum GraphKey_city: Graphs.VertexProperty {
                    static let defaultValue: String = "Paris"
                }
            }
            """
        }
    }

    @Test func missingTypeAndDefault() {
        assertMacro {
            """
            extension VertexPropertyValues {
                @VertexField var city
            }
            """
        } diagnostics: {
            """
            extension VertexPropertyValues {
                @VertexField var city
                                 ┬───
                                 ╰─ 🛑 Declare an explicit type and a default value for field 'city'.
            }
            """
        }
    }

    @Test func immutableField() {
        assertMacro {
            """
            extension EdgePropertyValues {
                @EdgeField public let minutes: UInt = 1
            }
            """
        } diagnostics: {
            """
            extension EdgePropertyValues {
                @EdgeField public let minutes: UInt = 1
                                  ┬──
                                  ╰─ 🛑 Field 'minutes' needs a setter. Declare it with 'var'.
                                     ✏️ Replace 'let' with 'var'
            }
            """
        } fixes: {
            """
            extension EdgePropertyValues {
                @EdgeField public var minutes: UInt = 1
            }
            """
        } expansion: {
            """
            extension EdgePropertyValues {
                public var minutes: UInt {
                    get {
                        self[GraphKey_minutes.self]
                    }
                    set {
                        self[GraphKey_minutes.self] = newValue
                    }
                }

                private enum GraphKey_minutes: Graphs.EdgeProperty {
                    static let defaultValue: UInt = 1
                }
            }
            """
        }
    }

    @Test func optionalDefault() {
        // SwiftSyntax 603 retains the trailing comment when expanding accessors.
        #if compiler(>=6.3)
            let comment = " // cents"
        #else
            let comment = ""
        #endif
        assertMacro {
            """
            extension EdgePropertyValues {
                @EdgeField public var fare: UInt? // cents
            }
            """
        } diagnostics: {
            """
            extension EdgePropertyValues {
                @EdgeField public var fare: UInt? // cents
                                      ┬───
                                      ╰─ 🛑 Provide a default value for field 'fare' of type 'UInt?'.
                                         ✏️ Use 'nil' as the default value
            }
            """
        } fixes: {
            """
            extension EdgePropertyValues {
                @EdgeField public var fare: UInt? = nil // cents
            }
            """
        } expansion: {
            """
            extension EdgePropertyValues {
                public var fare: UInt? {\(comment)
                    get {
                        self[GraphKey_fare.self]
                    }
                    set {
                        self[GraphKey_fare.self] = newValue
                    }
                }

                private enum GraphKey_fare: Graphs.EdgeProperty {
                    static let defaultValue: UInt? = nil
                }
            }
            """
        }
    }

    @Test func wrongFieldMacro() {
        assertMacro {
            """
            extension Graphs.VertexPropertyValues {
                @EdgeField public var station: String = ""
            }
            """
        } diagnostics: {
            """
            extension Graphs.VertexPropertyValues {
                @EdgeField public var station: String = ""
                ┬─────────
                ╰─ 🛑 Use '@VertexField' for fields in 'Graphs.VertexPropertyValues'.
                   ✏️ Replace '@EdgeField' with '@VertexField'
            }
            """
        } fixes: {
            """
            extension Graphs.VertexPropertyValues {
                @VertexField public var station: String = ""
            }
            """
        } expansion: {
            """
            extension Graphs.VertexPropertyValues {
                public var station: String {
                    get {
                        self[GraphKey_station.self]
                    }
                    set {
                        self[GraphKey_station.self] = newValue
                    }
                }

                private enum GraphKey_station: Graphs.VertexProperty {
                    static let defaultValue: String = ""
                }
            }
            """
        }
    }

    @Test func unknownContainerKeepsDeclaredKind() {
        assertMacro {
            """
            extension Other.EdgePropertyValues {
                @VertexField var city: String = ""
            }
            """
        } expansion: {
            """
            extension Other.EdgePropertyValues {
                var city: String {
                    get {
                        self[GraphKey_city.self]
                    }
                    set {
                        self[GraphKey_city.self] = newValue
                    }
                }

                private enum GraphKey_city: Graphs.VertexProperty {
                    static let defaultValue: String = ""
                }
            }
            """
        }
    }

    @Test func ambiguousInitializer() {
        assertMacro {
            """
            extension VertexPropertyValues {
                @VertexField var city = String()
            }
            """
        } diagnostics: {
            """
            extension VertexPropertyValues {
                @VertexField var city = String()
                                 ┬───
                                 ╰─ 🛑 Declare an explicit type for field 'city'.
            }
            """
        }
    }

    @Test func propertyObserver() {
        assertMacro {
            """
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt = 1 { didSet {} }
            }
            """
        } diagnostics: {
            """
            extension EdgePropertyValues {
                @EdgeField var minutes: UInt = 1 { didSet {} }
                ┬─────────
                ╰─ 🛑 'minutes' already has accessors. Remove the field macro or replace the accessor block with a default value.
            }
            """
        }
    }
}
