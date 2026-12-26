import SwiftCompilerPlugin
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
        guard let variable = declaration.as(VariableDeclSyntax.self), variable.bindingSpecifier.text == "var",
            variable.bindings.count == 1, let binding = variable.bindings.first, binding.accessorBlock == nil,
            let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
            let type = binding.typeAnnotation?.type, let value = binding.initializer?.value
        else { throw MacroExpansionErrorMessage("Declare one property with an explicit type and default, such as var minutes: UInt = 1") }
        return ("GraphKey_" + name.filter { $0 != "`" }, type, value)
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
