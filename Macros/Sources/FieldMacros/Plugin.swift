import SwiftCompilerPlugin
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

@main
struct Plugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [VertexFieldMacro.self, EdgeFieldMacro.self]
}

struct VertexFieldMacro: PropertyField { static let kind = "VertexProperty" }
struct EdgeFieldMacro: PropertyField { static let kind = "EdgeProperty" }

protocol PropertyField: AccessorMacro, PeerMacro {
    static var kind: String { get }
}

extension PropertyField {
    static func field(_ declaration: some DeclSyntaxProtocol) throws -> (String, TypeSyntax, ExprSyntax) {
        func error(at node: some SyntaxProtocol, _ message: String, fixIts: [FixIt] = []) -> DiagnosticsError {
            DiagnosticsError(diagnostics: [Diagnostic(node: node, message: MacroExpansionErrorMessage(message), fixIts: fixIts)])
        }

        guard let variable = declaration.as(VariableDeclSyntax.self), variable.bindings.count == 1,
            let binding = variable.bindings.first, let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier
        else { throw error(at: declaration, "Declare one named property per field.") }

        let keyword = variable.bindingSpecifier
        if keyword.tokenKind == .keyword(.let) {
            let fix = FixIt.replace(
                message: MacroExpansionFixItMessage("Replace 'let' with 'var'"),
                oldNode: keyword,
                newNode: keyword.with(\.tokenKind, .keyword(.var))
            )
            throw error(at: keyword, "Field '\(name.text)' needs a setter. Declare it with 'var'.", fixIts: [fix])
        }
        if binding.accessorBlock != nil {
            throw MacroExpansionErrorMessage("'\(name.text)' already has accessors. Remove the field macro or replace the accessor block with a default value.")
        }
        guard let type = binding.typeAnnotation?.type else {
            let requirement = binding.initializer == nil ? "an explicit type and a default value" : "an explicit type"
            throw error(at: name, "Declare \(requirement) for field '\(name.text)'.")
        }
        guard let value = binding.initializer?.value else {
            throw error(at: name, "Provide a default value for field '\(name.text)' of type '\(type.trimmedDescription)'.")
        }
        return ("GraphKey_" + name.text.filter { $0 != "`" }, type, value)
    }

    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // The accessor expansion reports invalid declarations once for both roles.
        guard let (key, type, value) = try? field(declaration) else { return [] }
        return ["private enum \(raw: key): Graphs.\(raw: kind) { static let defaultValue: \(type) = \(value) }"]
    }

    static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        let (key, _, _) = try field(declaration)
        return ["get { self[\(raw: key).self] }", "set { self[\(raw: key).self] = newValue }"]
    }
}
