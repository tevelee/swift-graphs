import SwiftCompilerPlugin
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

@main
struct Plugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [VertexFieldMacro.self, EdgeFieldMacro.self]
}

struct VertexFieldMacro: PropertyField { static let kind = FieldKind.vertex }
struct EdgeFieldMacro: PropertyField { static let kind = FieldKind.edge }

enum FieldKind: String {
    case vertex = "Vertex"
    case edge = "Edge"

    var property: String { rawValue + "Property" }
    var macroName: String { rawValue + "Field" }

    init?(container: String) {
        switch container {
            case "VertexPropertyValues", "Graphs.VertexPropertyValues": self = .vertex
            case "EdgePropertyValues", "Graphs.EdgePropertyValues": self = .edge
            default: return nil
        }
    }
}

protocol PropertyField: AccessorMacro, PeerMacro {
    static var kind: FieldKind { get }
}

extension PropertyField {
    static func field(
        _ declaration: some DeclSyntaxProtocol,
        attribute: AttributeSyntax
    ) throws -> (String, TypeSyntax, ExprSyntax) {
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
        if let block = binding.accessorBlock {
            let fixes = removalFix(for: attribute, accessors: block)
            throw error(
                at: attribute,
                "'\(name.text)' already has accessors. Remove the field macro or replace the accessor block with a default value.",
                fixIts: fixes
            )
        }
        guard let type = binding.typeAnnotation?.type else {
            let requirement = binding.initializer == nil ? "an explicit type and a default value" : "an explicit type"
            throw error(at: name, "Declare \(requirement) for field '\(name.text)'.", fixIts: typeFix(for: binding))
        }
        guard let value = binding.initializer?.value else {
            let message = "Provide a default value for field '\(name.text)' of type '\(type.trimmedDescription)'."
            guard type.is(OptionalTypeSyntax.self) else { throw error(at: name, message) }
            var fixed = binding.with(\.trailingTrivia, [])
            fixed.initializer = InitializerClauseSyntax(
                equal: .equalToken(leadingTrivia: .space, trailingTrivia: .space),
                value: NilLiteralExprSyntax(),
                trailingTrivia: binding.trailingTrivia
            )
            let fix = FixIt.replace(
                message: MacroExpansionFixItMessage("Use 'nil' as the default value"),
                oldNode: binding,
                newNode: fixed
            )
            throw error(at: name, message, fixIts: [fix])
        }

        return ("GraphKey_" + name.text.filter { $0 != "`" }, type.trimmed, value.trimmed)
    }

    private static func propertyKind(for attribute: AttributeSyntax, in context: some MacroExpansionContext) -> FieldKind {
        guard let container = context.lexicalContext.first?.as(ExtensionDeclSyntax.self)?.extendedType.trimmedDescription,
            let expected = FieldKind(container: container), expected != kind,
            let name = attribute.attributeName.lastToken(viewMode: .sourceAccurate)
        else { return kind }

        let fix = FixIt.replace(
            message: MacroExpansionFixItMessage("Replace '@\(name.text)' with '@\(expected.macroName)'"),
            oldNode: name,
            newNode: name.with(\.tokenKind, .identifier(expected.macroName))
        )
        let message = MacroExpansionErrorMessage("Use '@\(expected.macroName)' for fields in '\(container)'.")
        context.diagnose(Diagnostic(node: attribute, message: message, fixIt: fix))
        // Expand the expected key so the generated accessors don't produce two more errors.
        return expected
    }

    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // The accessor expansion reports malformed declarations. Only the peer chooses the property kind.
        guard let (key, type, value) = try? field(declaration, attribute: node) else { return [] }
        let property = propertyKind(for: node, in: context).property
        return ["private enum \(raw: key): Graphs.\(raw: property) { static let defaultValue: \(type) = \(value) }"]
    }

    static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        let (key, _, _) = try field(declaration, attribute: node)
        return ["get { self[\(raw: key).self] }", "set { self[\(raw: key).self] = newValue }"]
    }
}

private func typeFix(for binding: PatternBindingSyntax) -> [FixIt] {
    guard let value = binding.initializer?.value else { return [] }
    let type: TypeSyntax
    switch value.as(ExprSyntaxEnum.self) {
        case .stringLiteralExpr: type = "String"
        case .booleanLiteralExpr: type = "Bool"
        case .integerLiteralExpr(let literal) where Int(literal.literal.text) != nil: type = "Int"
        case .floatLiteralExpr(let literal) where Double(literal.literal.text)?.isFinite == true: type = "Double"
        default: return []
    }
    let pattern = binding.pattern
    let annotated = PatternBindingSyntax(
        pattern: pattern.with(\.trailingTrivia, []),
        typeAnnotation: TypeAnnotationSyntax(colon: .colonToken(trailingTrivia: .space), type: type),
        trailingTrivia: pattern.trailingTrivia
    )
    return [.replace(message: MacroExpansionFixItMessage("Insert ': \(type)'"), oldNode: pattern, newNode: annotated)]
}

private func removalFix(for attribute: AttributeSyntax, accessors: AccessorBlockSyntax) -> [FixIt] {
    // Removing the macro must leave a computed property, not storage with observers.
    if case .accessors(let list) = accessors.accessors,
        !list.contains(where: { $0.accessorSpecifier.tokenKind == .keyword(.get) })
    {
        return []
    }
    let trailing = attribute.trailingTrivia
    let removed = TokenSyntax.unknown(
        "",
        leadingTrivia: attribute.leadingTrivia,
        trailingTrivia: trailing.allSatisfy(\.isSpaceOrTab) ? [] : trailing
    )
    return [.replace(message: MacroExpansionFixItMessage("Remove '\(attribute.trimmedDescription)'"), oldNode: attribute, newNode: removed)]
}
