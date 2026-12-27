#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import OrderedCollections

    /// The vertices and edges that a DOT text describes, each with the attributes that apply to it.
    ///
    /// Follows the [DOT grammar](https://graphviz.org/doc/info/lang.html). Names that Graphviz would want quoted,
    /// such as `a.b`, are accepted as they are.
    struct DOTDocument {
        struct Edge {
            let source: Int
            let destination: Int
            var attributes: [String: SerializedValue]
        }

        /// The attributes of each vertex, in the order the text first names them. Edges refer to these positions.
        private(set) var vertices: [[String: SerializedValue]] = []
        private(set) var edges: [Edge] = []

        /// The name of each vertex as ``DOTFormat`` received it, in the order of ``vertices``.
        var vertexNames: [String] {
            var names = Array(repeating: "", count: vertices.count)
            for (name, position) in positions { names[position] = Self.unescaped(name) }
            return names
        }

        /// Undoes the writer's escaping. It doubles each backslash, because one before the closing quote would escape the quote.
        /// Graphviz keeps both in the name, and so does the scanner.
        private static func unescaped(_ name: String) -> String {
            guard name.unicodeScalars.contains("\\") else { return name }
            var result = ""
            var scalars = name.unicodeScalars[...]
            while let scalar = scalars.popFirst() {
                result.unicodeScalars.append(scalar)
                if scalar == "\\", scalars.first == "\\" { scalars.removeFirst() }
            }
            return result
        }

        private var positions: [String: Int] = [:]
        private var isStrict = false
        private var isDirected = true
        /// The edge between two vertices of a strict graph, which has at most one.
        private var strictEdges: [Pair<Int, Int>: Int] = [:]

        /// Strict DOT identifies an edge by its endpoints. Only undirected edges ignore their order.
        /// Readers use vertex positions and writers use the identifiers in the file.
        static func strictEdgeKey<ID: Hashable & Comparable>(from source: ID, to destination: ID, directed: Bool) -> Pair<ID, ID> {
            if !directed, destination < source { return Pair(destination, source) }
            return Pair(source, destination)
        }

        /// The statements between two braces.
        private struct Scope {
            /// Tells this subgraph apart from others, including those with the same name in another subgraph.
            let id: Int
            var key: SubgraphKey?
            var vertices: OrderedSet<Int> = []
            var vertexDefaults: [String: SerializedValue] = [:]
            var edgeDefaults: [String: SerializedValue] = [:]
            /// The statement being read, with one entry for each side of an edge operator.
            var statement: [Side] = []
        }

        /// A subgraph name and the scope around it. The same name in another scope is another subgraph.
        private struct SubgraphKey: Hashable {
            let parent: Int
            let name: String
        }

        /// One side of an edge operator, or a vertex or subgraph on its own.
        private struct Side {
            var vertices: OrderedSet<Int>
            var subgraph: SubgraphKey?
        }

        /// The open scopes, from the whole graph to the innermost subgraph. Nesting uses no call stack.
        private var scopes: [Scope] = []
        private var scopeCount = 0
        private var subgraphs: [SubgraphKey: Scope] = [:]

        // Cache only the active defaults. Named subgraphs store their local
        // declarations and can reopen under a different set of outer defaults.
        private var cachedVertexDefaults: [String: SerializedValue]?
        private var cachedEdgeDefaults: [String: SerializedValue]?

        private mutating func invalidateDefaults(for scope: Scope) {
            if !scope.vertexDefaults.isEmpty { cachedVertexDefaults = nil }
            if !scope.edgeDefaults.isEmpty { cachedEdgeDefaults = nil }
        }

        /// Opens a new scope, or continues the subgraph that already has this name in the current scope.
        private mutating func openScope(named name: String? = nil) {
            let key = name.map { SubgraphKey(parent: scopes[scopes.count - 1].id, name: $0) }
            if let key, let existing = subgraphs[key] {
                invalidateDefaults(for: existing)
                scopes.append(existing)
            } else {
                scopes.append(Scope(id: scopeCount, key: key))
                scopeCount += 1
            }
        }

        /// - Throws: ``SerializationError/invalidFormat(_:)`` when the text does not follow the grammar.
        init(parsing text: String) throws {
            var scanner = DOTScanner(text)
            var start = scanner
            var kind = try scanner.name()?.keyword
            if kind == "strict" {
                isStrict = true
                start = scanner
                kind = try scanner.name()?.keyword
            }
            switch kind {
                case "graph": isDirected = false
                case "digraph": isDirected = true
                default: throw start.error("Expected 'graph' or 'digraph'")
            }
            if !scanner.skip("{") {
                guard let name = try scanner.name(), name.keyword == nil, scanner.skip("{") else {
                    throw scanner.error("Expected a graph name followed by '{' or just '{'")
                }
            }
            openScope()
            while !scopes.isEmpty { try readStatementPart(from: &scanner) }
            guard scanner.isAtEnd else { throw scanner.error("The text continues after the end of the graph") }
        }

        /// Reads one brace, separator, default or attribute statement, or one side of an edge statement.
        private mutating func readStatementPart(from scanner: inout DOTScanner) throws {
            let isEdgeOpen = !scopes[scopes.count - 1].statement.isEmpty
            if scanner.skip("{") {
                openScope()
            } else if !isEdgeOpen, scanner.skip(";") {
                return
            } else if !isEdgeOpen, scanner.skip("}") {
                let closed = scopes.removeLast()
                invalidateDefaults(for: closed)
                if let key = closed.key { subgraphs[key] = closed }
                if !scopes.isEmpty {
                    try finishSide(Side(vertices: closed.vertices, subgraph: closed.key), isSubgraph: true, scanner: &scanner)
                }
            } else if let name = try scanner.name() {
                switch name.keyword {
                    case "subgraph":
                        let name = try scanner.name()?.text
                        guard scanner.skip("{") else { throw scanner.error("A subgraph has no '{ … }' body") }
                        openScope(named: name)
                    case "graph" where !isEdgeOpen:
                        _ = try scanner.attributes(required: true)
                    case "node" where !isEdgeOpen:
                        cachedVertexDefaults = nil
                        scopes[scopes.count - 1].vertexDefaults.merge(try scanner.attributes(required: true)) { $1 }
                    case "edge" where !isEdgeOpen:
                        cachedEdgeDefaults = nil
                        scopes[scopes.count - 1].edgeDefaults.merge(try scanner.attributes(required: true)) { $1 }
                    case .some:
                        throw scanner.error("'\(name.text)' is a keyword")
                    case nil where !isEdgeOpen && scanner.skip("="):
                        // An attribute of the graph or subgraph, such as `rankdir=LR`.
                        guard try scanner.name(in: .attribute) != nil else { throw scanner.error("'\(name.text)' has no value") }
                    case nil:
                        var side: OrderedSet = [try vertex(named: name.text, scanner: &scanner)]
                        while scanner.skip(",") {
                            guard let next = try scanner.name(), next.keyword == nil else { throw scanner.error("A name is missing after ','") }
                            side.append(try vertex(named: next.text, scanner: &scanner))
                        }
                        try finishSide(Side(vertices: side), isSubgraph: false, scanner: &scanner)
                }
            } else {
                throw scanner.unexpected(isEdgeOpen ? "An edge has no end" : nil)
            }
        }

        /// The vertex with the given name, after its port. A new one gets the defaults of the open scopes.
        private mutating func vertex(named name: String, scanner: inout DOTScanner) throws -> Int {
            while scanner.skip(":") {
                guard try scanner.name() != nil else { throw scanner.error("A port has no name") }
            }
            if let position = positions[name] { return position }
            positions[name] = vertices.count
            let defaults = cachedVertexDefaults ?? scopes.reduce(into: [:]) { $0.merge($1.vertexDefaults) { $1 } }
            cachedVertexDefaults = defaults
            vertices.append(defaults)
            return vertices.count - 1
        }

        /// Adds one side to the open statement, and completes the statement unless an edge operator follows.
        private mutating func finishSide(_ side: Side, isSubgraph: Bool, scanner: inout DOTScanner) throws {
            let scope = scopes.count - 1
            // Only a subgraph can become a side of an edge statement.
            if scope > 0 {
                if scopes[scope].vertices.isEmpty {
                    scopes[scope].vertices = side.vertices
                } else {
                    scopes[scope].vertices.formUnion(side.vertices)
                }
            }
            scopes[scope].statement.append(side)
            if try scanner.skipEdgeOperator(directed: isDirected) { return }

            let attributes = try scanner.attributes()
            let statement = scopes[scope].statement
            scopes[scope].statement = []
            if statement.count == 1 {
                // Attributes after a subgraph alone describe the subgraph.
                if !isSubgraph { for vertex in side.vertices { vertices[vertex].merge(attributes) { $1 } } }
                return
            }
            let defaults = cachedEdgeDefaults ?? scopes.reduce(into: [:]) { $0.merge($1.edgeDefaults) { $1 } }
            cachedEdgeDefaults = defaults
            // All new edges share the statement's values. A repeated strict
            // edge takes only explicit attributes, preserving its old defaults.
            let initial = attributes.isEmpty ? defaults : defaults.merging(attributes) { $1 }
            // Each vertex on one side connects to each vertex on the next.
            // A named subgraph can gain vertices from a later side, so look up what it holds now.
            let sides = statement.map { side in side.subgraph.flatMap { subgraphs[$0]?.vertices } ?? side.vertices }
            for (sources, destinations) in zip(sides, sides.dropFirst()) {
                for source in sources {
                    for destination in destinations { addEdge(from: source, to: destination, attributes, initial: initial) }
                }
            }
        }

        private mutating func addEdge(
            from source: Int,
            to destination: Int,
            _ attributes: [String: SerializedValue],
            initial: [String: SerializedValue]
        ) {
            if isStrict {
                let ends = Self.strictEdgeKey(from: source, to: destination, directed: isDirected)
                if let existing = strictEdges[ends] {
                    edges[existing].attributes.merge(attributes) { $1 }
                    return
                }
                strictEdges[ends] = edges.count
            }
            edges.append(Edge(source: source, destination: destination, attributes: initial))
        }
    }

    /// Reads the names and symbols of a DOT text one after another, without the white space and comments between them.
    ///
    /// Works on Unicode scalars, because a combining mark can join a delimiter in one `Character`.
    private struct DOTScanner {
        enum Position {
            case statement
            case attribute
        }

        struct Name {
            let text: String
            var isQuoted = false

            /// The keyword this is, in lower case. A quoted name is never a keyword.
            var keyword: String? {
                // Every keyword has between 4 and 8 letters.
                guard !isQuoted, (4 ... 8).contains(text.utf8.count) else { return nil }
                let word = text.lowercased()
                return DOTKeywords.all.contains(word) ? word : nil
            }
        }

        private let characters: [Unicode.Scalar]
        private var index = 0

        init(_ text: String) {
            characters = Array(text.unicodeScalars)
            skipSpace()
        }

        var isAtEnd: Bool { index == characters.count }

        /// Moves past `symbol` if it comes next.
        mutating func skip(_ symbol: Unicode.Scalar) -> Bool {
            guard index < characters.count, characters[index] == symbol else { return false }
            index += 1
            skipSpace()
            return true
        }

        mutating func skipEdgeOperator(directed: Bool) throws -> Bool {
            guard isEdgeOperator(at: index) else { return false }
            guard isPair("-", ">", at: index) == directed else {
                throw error(directed ? "A digraph uses '->' for edges" : "A graph uses '--' for edges")
            }
            index += 2
            skipSpace()
            return true
        }

        /// Reads the name that comes next, or returns `nil` before a symbol and at the end of the text.
        mutating func name(in position: Position = .statement) throws -> Name? {
            guard index < characters.count else { return nil }
            defer { skipSpace() }
            switch characters[index] {
                case "\"":
                    var text = try quotedText(in: position)
                    skipSpace()
                    while skip("+") {
                        guard index < characters.count, characters[index] == "\"" else { throw error("A quoted string is missing after '+'") }
                        text += try quotedText(in: position)
                        skipSpace()
                    }
                    return Name(text: text, isQuoted: true)
                case "<":
                    return Name(text: try formattedText(), isQuoted: true)
                default:
                    let start = index
                    while index < characters.count, !endsBareName(at: index, in: position) { index += 1 }
                    return start == index ? nil : Name(text: text(start ..< index))
            }
        }

        /// Reads the attribute blocks (`[…]`) that come next, if any. A later value replaces an earlier one.
        mutating func attributes(required: Bool = false) throws -> [String: SerializedValue] {
            if required, index == characters.count || characters[index] != "[" {
                throw error("Expected an attribute block")
            }
            var attributes: [String: SerializedValue] = [:]
            while skip("[") {
                while !skip("]") {
                    if skip(",") || skip(";") { continue }
                    guard let name = try self.name(in: .attribute) else { throw unexpected("An attribute block has no end") }
                    guard skip("=") else { throw error("'\(name.text)' has no '='") }
                    guard let value = try self.name(in: .attribute) else { throw error("'\(name.text)' has no value") }
                    attributes[name.text] = .text(value.text)
                }
            }
            return attributes
        }

        func error(_ message: String) -> SerializationError {
            var line = 1
            for i in 0 ..< index {
                if characters[i] == "\n" || (characters[i] == "\r" && !isPair("\r", "\n", at: i)) { line += 1 }
            }
            return .invalidFormat("DOT input, line \(line): \(message)")
        }

        /// The error for a symbol that cannot come next.
        func unexpected(_ message: String? = nil) -> SerializationError {
            if let message { return error(message) }
            return error(isAtEnd ? "The text ends before its last '}'" : "Unexpected '\(characters[index])'")
        }

        private func text(_ range: Range<Int>) -> String {
            String(String.UnicodeScalarView(characters[range]))
        }

        private func isPair(_ first: Unicode.Scalar, _ second: Unicode.Scalar, at index: Int) -> Bool {
            index + 1 < characters.count && characters[index] == first && characters[index + 1] == second
        }

        private func isEdgeOperator(at index: Int) -> Bool {
            isPair("-", ">", at: index) || isPair("-", "-", at: index)
        }

        private func endsBareName(at index: Int, in position: Position) -> Bool {
            let character = characters[index]
            if Self.isSpace(character) || isPair("/", "/", at: index) || isPair("/", "*", at: index) { return true }
            switch character {
                case "[", "]", ",", ";", "=", "\"": return true
                case "{", "}": return true
                case ":": return position == .statement
                default: return position == .statement && isEdgeOperator(at: index)
            }
        }

        /// White space, including the byte order mark that some editors put at the start of a file.
        private static func isSpace(_ character: Unicode.Scalar) -> Bool {
            // Most of the text is ASCII, which needs no Unicode table.
            guard character.isASCII else { return character.properties.isWhitespace || character == "\u{FEFF}" }
            return character == " " || ("\t" ... "\r").contains(character)
        }

        /// Moves past white space and comments: `//` to the end of the line, `/* … */`, and lines that start with `#`,
        /// which Graphviz treats as C preprocessor output.
        private mutating func skipSpace() {
            func isLineBreak(_ character: Unicode.Scalar) -> Bool { character == "\n" || character == "\r" }
            while index < characters.count {
                let isAtLineStart = index == 0 || isLineBreak(characters[index - 1]) || characters[index - 1] == "\u{FEFF}"
                if Self.isSpace(characters[index]) {
                    index += 1
                } else if isPair("/", "/", at: index) || (characters[index] == "#" && isAtLineStart) {
                    while index < characters.count, !isLineBreak(characters[index]) { index += 1 }
                } else if isPair("/", "*", at: index) {
                    var end = index + 2
                    while end < characters.count, !isPair("*", "/", at: end) { end += 1 }
                    // Leave an unfinished comment at its opening slash so the parser rejects it.
                    guard end < characters.count else { return }
                    index = end + 2
                } else {
                    return
                }
            }
        }

        /// Reads the quoted string that comes next. A backslash before a line break continues the text on the next line.
        private mutating func quotedText(in position: Position) throws -> String {
            let start = index
            var text = ""
            index += 1
            while index < characters.count {
                let character = characters[index]
                index += 1
                if character == "\"" { return text }
                guard character == "\\", index < characters.count else {
                    text.unicodeScalars.append(character)
                    continue
                }
                let escaped = characters[index]
                index += 1
                switch escaped {
                    case "\"": text += "\""
                    case "\n": break
                    case "\r": if index < characters.count, characters[index] == "\n" { index += 1 }
                    case "\\" where position == .attribute: text += "\\"
                    // Graphviz breaks the line at each of these and differs only in how it aligns the text.
                    case "n" where position == .attribute, "l" where position == .attribute, "r" where position == .attribute: text += "\n"
                    default:
                        text += "\\"
                        text.unicodeScalars.append(escaped)
                }
            }
            index = start
            throw error("A quoted string has no end")
        }

        /// Reads the text between the angle brackets that come next, which can hold further pairs of them.
        private mutating func formattedText() throws -> String {
            let start = index
            var depth = 0
            while index < characters.count {
                // Angle brackets in XML comments or quoted tag attributes are literal text.
                if characters[index...].starts(with: "<!--".unicodeScalars) {
                    index += 4
                    while index < characters.count, !characters[index...].starts(with: "-->".unicodeScalars) { index += 1 }
                    guard index < characters.count else { break }
                    index += 3
                    continue
                }
                if depth > 1, characters[index] == "\"" || characters[index] == "'" {
                    let quote = characters[index]
                    index += 1
                    while index < characters.count, characters[index] != quote { index += 1 }
                    guard index < characters.count else { break }
                    index += 1
                    continue
                }
                if characters[index] == "<" { depth += 1 }
                if characters[index] == ">" { depth -= 1 }
                index += 1
                if depth == 0 { return text(start + 1 ..< index - 1) }
            }
            index = start
            throw error("Formatted text has no end")
        }
    }

    /// Words that DOT reads as syntax unless quoted, compared without case.
    enum DOTKeywords {
        static let all: Set<String> = ["node", "edge", "graph", "digraph", "subgraph", "strict"]
    }
#endif
