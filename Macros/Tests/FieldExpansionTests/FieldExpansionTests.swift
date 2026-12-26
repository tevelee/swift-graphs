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
                    static let defaultValue: UInt  = 1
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
                    static let defaultValue: UInt  = 2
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
                    static let defaultValue: Set<String>  = ["local"]
                }
            }
            """
        }
    }

    @Test func computedFieldIsDiagnosedOnce() {
        assertMacro {
            """
            extension VertexPropertyValues {
                @VertexField var city: String { "Paris" }
            }
            """
        } diagnostics: {
            """
            extension VertexPropertyValues {
                @VertexField var city: String { "Paris" }
                ┬───────────
                ╰─ 🛑 Declare one property with an explicit type and default, such as var minutes: UInt = 1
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
                ┬─────────
                ╰─ 🛑 Declare one property with an explicit type and default, such as var minutes: UInt = 1
            }
            """
        }
    }
}
