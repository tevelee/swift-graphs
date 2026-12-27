import Foundation
import SwiftParser
import SwiftSyntax
import SwiftSyntaxBuilder

// Prototype. Derive declarations from enabled source. The existing
// placeholders and conformances determine which strategies can be erased.
let files = FileManager.default
let root = "Sources/Graphs"
let output = ".build/study/DisabledTraits"
let prefix = "!GRAPHS_USES_TRAITS || GRAPHS_"
let off = "GRAPHS_USES_TRAITS && !GRAPHS_"
let traits = Set(["PATHFINDING", "CONNECTIVITY", "GENERATION", "OPTIMIZATION", "ANALYSIS", "PLANARITY", "ADVANCED"])
struct API: Decodable {
    let protocols: Set<String>
    let gated: Set<String>
    let methods: [String: Int]
    let factories: [String: Int]
}
let api = try JSONDecoder().decode(API.self, from: Data(contentsOf: URL(fileURLWithPath: ".build/study/inventory.json")))
let graphOwners = Set(api.methods.keys.map { String($0.prefix(while: { $0 != "." })) }).union(["RandomGraphConstructible", "PlanarEmbedding"])
let basic = CommandLine.arguments.contains("--basic")

struct Entry {
    let path: String
    let condition: String
    let owner: String
    let ext: String
    let decl: FunctionDeclSyntax
    var selector: String {
        decl.name.text + "(" + decl.signature.parameterClause.parameters.map { $0.firstName.text + ":" }.joined() + ")"
    }
    var key: String { condition + " " + owner + "." + selector }
    var isStatic: Bool { decl.modifiers.contains { $0.name.text == "static" } }
}

final class Inventory: SyntaxVisitor {
    var path = ""
    var entries: [Entry] = []
    var placeholders: Set<String> = []
    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        if path.hasPrefix("DisabledTraits/") { placeholders.insert(node.name.text) }
        return .visitChildren
    }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        if path.hasPrefix("DisabledTraits/") { placeholders.insert(node.name.text) }
        return .visitChildren
    }
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard node.modifiers.contains(where: { $0.name.text == "public" }) else { return .skipChildren }
        var ancestor = node.parent
        var guards: [String] = []
        var owner = ""
        var ext = ""
        while let parent = ancestor {
            if let clause = parent.as(IfConfigClauseSyntax.self) { guards.insert(clause.condition?.trimmedDescription ?? "else", at: 0) }
            if let decl = parent.as(ExtensionDeclSyntax.self) {
                owner = decl.extendedType.trimmedDescription
                ext = decl.genericWhereClause?.trimmedDescription ?? ""
            }
            if parent.is(StructDeclSyntax.self) || parent.is(EnumDeclSyntax.self) || parent.is(ClassDeclSyntax.self) { owner = "#" }
            ancestor = parent.parent
        }
        let guardText = guards.joined(separator: ";")
        let condition = String(guardText.dropFirst(guardText.hasPrefix(prefix) ? prefix.count : guardText.hasPrefix(off) ? off.count : 0))
        if path.hasPrefix("DisabledTraits/") || guardText.hasPrefix(prefix) {
            entries.append(Entry(path: path, condition: condition, owner: owner, ext: ext, decl: node))
        }
        return .skipChildren
    }
}

// Stand-ins expose no implementation-specific events.
final class Events: SyntaxRewriter {
    override func visit(_ node: MemberTypeSyntax) -> TypeSyntax {
        if node.name.text == "Event", node.baseType.is(IdentifierTypeSyntax.self),
            node.baseType.as(IdentifierTypeSyntax.self)?.genericArgumentClause != nil
        {
            return TypeSyntax(IdentifierTypeSyntax(name: .identifier("Never")))
        }
        return super.visit(node)
    }
}

struct Stub {
    let rule: String
    let header: String
    let function: String
}

func generate(_ entry: Entry) -> [Stub] {
    guard traits.contains(entry.condition) else { return [] }
    var fn = entry.decl
    let attrs = fn.attributes.trimmedDescription
    guard !attrs.contains("unavailable"), !attrs.contains("deprecated") else { return [] }
    fn.attributes = []
    fn.body = nil
    func emit(_ rule: String, _ ext: String = "") -> Stub {
        let header = "extension " + entry.owner + (ext.isEmpty ? "" : " " + ext)
        let priority = attrs.contains("@_disfavoredOverload") ? "@_disfavoredOverload\n" : ""
        let function = priority + "@_alwaysEmitIntoClient\n" + fn.trimmedDescription + " { disabledTrait() }"
        return Stub(rule: rule, header: header, function: function)
    }
    if graphOwners.contains(entry.owner) {
        fn = Events().rewrite(fn).as(FunctionDeclSyntax.self)!
        guard !fn.tokens(viewMode: .sourceAccurate).contains(where: { unavailable.contains($0.text) }) else { return [] }
        return [emit("operation", entry.ext)]
    }
    guard api.protocols.contains(entry.owner), entry.isStatic,
        let requirements = fn.genericWhereClause?.requirements,
        let same = requirements.compactMap({ $0.requirement.as(SameTypeRequirementSyntax.self) })
            .first(where: { $0.leftType.trimmedDescription == "Self" }),
        let result = fn.signature.returnClause?.type
    else { return [] }
    // A concrete strategy can supply a constraint implicitly. Erasing it
    // would leave a dependent member without its protocol requirement.
    guard !fn.signature.trimmedDescription.contains(".Distance") || fn.trimmedDescription.contains(": NonnegativeWeight") else { return [] }
    let selfType = same.rightType.trimmedDescription
    let repeated = selfType.hasPrefix("RepeatedSingleSource<")
    let alternate = result.trimmedDescription != "Self"
    if basic && (alternate || entry.owner == "SearchAlgorithm") { return [] }
    // Unwrap only a direct graph parameter. Nested strategies and factories
    // keyed by the search itself stay handwritten.
    let concrete = alternate ? result : same.rightType.as(TypeSyntax.self)
    guard let type = concrete?.as(IdentifierTypeSyntax.self),
        let args = type.genericArgumentClause?.arguments.map({ $0.argument.trimmedDescription }),
        let graph = args.first,
        let parameter = fn.genericParameterClause?.parameters.first(where: { $0.name.text == graph }),
        parameter.inheritedType?.trimmedDescription.hasSuffix("Algorithm") != true
    else { return [] }
    let isDistance = fn.trimmedDescription.contains(": NonnegativeWeight")
    var value = args.dropFirst().first ?? "Never"
    if isDistance && value != "Never" { value += ".Distance" }
    // These two strategies omit the cost type from their generic arguments.
    let fixed = ["Dial": "Int", "BidirectionalBreadthFirstSearch": "UInt"]
    if let cost = fixed[type.name.text] {
        if basic { return [] }
        value = cost
    }
    let original = fn
    func factory(_ placeholder: String, rule: String, ext: String = "") -> Stub {
        let replacement = "\(placeholder)<\(graph), \(value)>"
        let target = repeated ? "RepeatedSingleSource<\(replacement)>" : replacement
        fn = original
        if alternate { fn.signature.returnClause?.type = TypeSyntax(stringLiteral: repeated ? replacement : "Self").with(\.trailingTrivia, .space) }
        var updated = same
        updated.rightType = .type(TypeSyntax(stringLiteral: target))
        fn.genericWhereClause?.requirements = GenericRequirementListSyntax(
            requirements.map { item in
                var item = item
                if item.requirement.as(SameTypeRequirementSyntax.self) == same { item.requirement = .sameTypeRequirement(updated) }
                return item
            }
        )
        return emit(rule, ext)
    }
    if entry.owner == "SearchAlgorithm" {
        return [
            factory("DisabledAlgorithm", rule: "search"),
            factory("DisabledSearch", rule: "search", ext: "where Graph.VertexDescriptor: Hashable"),
        ]
    }
    return [factory("DisabledAlgorithm", rule: alternate ? "adapter" : "factory")]
}

let inventory = Inventory(viewMode: .sourceAccurate)
var manual: [String: String] = [:]
for path in try files.subpathsOfDirectory(atPath: root).sorted() where path.hasSuffix(".swift") && !path.contains(".docc/") {
    let source = try String(contentsOfFile: root + "/" + path, encoding: .utf8)
    if path.hasPrefix("DisabledTraits/") { manual[path] = source }
    if !source.contains("GRAPHS_") { continue }
    inventory.path = path
    inventory.walk(Parser.parse(source: source))
}

let unavailable = api.gated.subtracting(inventory.placeholders)
let old = inventory.entries.filter { manual[$0.path] != nil }
let new = inventory.entries.filter { manual[$0.path] == nil }
let originals = Dictionary(grouping: old, by: \.key)
let enabled = Dictionary(grouping: new, by: \.key)
var groups: [String: [String]] = [:]
var replaced: [Entry] = []
var rules: [String: Int] = [:]
var audit: [String] = []
var review: [String] = []
var emitted: [Entry] = []

// Strict comparison. Keep generic parameter names, constraints and overload
// attributes, ignoring trivia and the unavailable function's body.
func tokens(_ text: String) -> [String] {
    Parser.parse(source: text).tokens(viewMode: .sourceAccurate).map(\.text)
}
func shape(_ header: String, _ fn: FunctionDeclSyntax) -> [String] {
    var decl = fn
    decl.body = nil
    return tokens(header + " { " + decl.trimmedDescription + " {} }")
}

for key in enabled.keys.sorted() {
    let entries = enabled[key]!
    let candidates = entries.map { ($0, generate($0)) }.filter { !$0.1.isEmpty }
    let stubs = candidates.flatMap { entry, outputs in outputs.map { (entry, $0) } }
    if stubs.isEmpty { continue }
    let prior = originals[key] ?? []
    if !prior.isEmpty && stubs.count != prior.count {
        print("Review overload counts", key, prior.count, stubs.count)
        continue
    }
    emitted += candidates.map { $0.0 }
    replaced += prior
    var shapes = prior.map { shape("extension " + $0.owner + " " + $0.ext, $0.decl) }
    let trait = entries[0].condition
    for (entry, stub) in stubs {
        let proposed = tokens(stub.header + " { " + stub.function.replacingOccurrences(of: "{ disabledTrait() }", with: "{}") + " }")
        if let match = shapes.firstIndex(of: proposed) {
            shapes.remove(at: match)
        } else if !prior.isEmpty {
            review.append(key + "\t" + entry.path)
        }
        let message = "Enable the \\\"\(trait.capitalized)\\\" trait of swift-graphs in Package.swift."
        let header = "#if \(off)\(trait)\n@available(*, unavailable, message: \"\(message)\")\n\(stub.header) {"
        groups[header, default: []].append(stub.function)
        rules[prior.isEmpty ? "new" : stub.rule, default: 0] += 1
        audit.append([prior.isEmpty ? "new" : stub.rule, key, entry.path].joined(separator: "\t"))
    }
}
try files.createDirectory(atPath: output, withIntermediateDirectories: true)
let removed = Dictionary(grouping: replaced, by: \.path)
for path in manual.keys.sorted() {
    let source = manual[path]!
    var bytes = Array(source.utf8)
    for entry in (removed[path] ?? []).sorted(by: { $0.decl.position > $1.decl.position }) {
        bytes.removeSubrange(entry.decl.position.utf8Offset ..< entry.decl.endPosition.utf8Offset)
    }
    try Data(bytes).write(to: URL(fileURLWithPath: ".build/study/" + path))
    let existing = old.filter { $0.path == path }
    print(path, removed[path]?.count ?? 0, "/", existing.count)
}
// Count original declarations once. Multiple stand-ins can correspond to one enabled factory.
print("Same declaration tokens", replaced.count - review.count, "/", replaced.count)
try review.joined(separator: "\n").appending("\n").write(toFile: ".build/study/review.tsv", atomically: true, encoding: .utf8)
var gaps: [String] = []
for counters in [api.methods, api.factories] {
    var missing = counters
    for entry in emitted { missing[entry.owner + "." + entry.selector, default: 0] -= 1 }
    let positive = missing.filter { $0.value > 0 }
    print("Outside generation", positive.values.reduce(0, +), "/", counters.values.reduce(0, +), "API diff overloads")
    gaps += positive.map { "\($0.value)\t\($0.key)" }
}
try gaps.sorted().joined(separator: "\n").appending("\n").write(toFile: ".build/study/gaps.tsv", atomically: true, encoding: .utf8)
let generated = groups.keys.sorted().map { header in
    header + "\n" + groups[header]!.joined(separator: "\n").split(separator: "\n").map { "    " + $0 }.joined(separator: "\n") + "\n}\n#endif\n"
}.joined(separator: "\n")
try generated.write(toFile: output + "/Generated.swift", atomically: true, encoding: .utf8)
try audit.joined(separator: "\n").appending("\n").write(toFile: ".build/study/audit.tsv", atomically: true, encoding: .utf8)
print("Replaced", replaced.count, "/", old.count, "public functions,", replaced.filter(\.isStatic).count, "/", old.filter(\.isStatic).count, "static")
for rule in rules.keys.sorted() { print(rule, rules[rule]!) }
