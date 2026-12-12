import Foundation
import Graphs

/// The first byte selects JSON, GraphML, DOT or a generated DOT identifier.
///
/// Any input may be rejected with an error. An accepted input must not trap, and the library's
/// own rendering of what it read must read back to the same graph and render identically.
@_cdecl("LLVMFuzzerTestOneInput")
public func fuzzReaders(_ start: UnsafeRawPointer?, _ count: Int) -> CInt {
    guard let start, count > 0 else { return 0 }
    let bytes = UnsafeRawBufferPointer(start: start, count: count)
    let document = Data(bytes.dropFirst())
    switch bytes[0] % 4 {
        case 0: check(document, write: .json(prettyPrint: false, includeMetadata: true), read: .json())
        case 1: check(document, write: .graphML(directed: true, includeSchema: true), read: .graphML())
        case 2: check(document, write: .dot(directed: true, graphName: "G"), read: .dot())
        default: checkIdentifier(String(decoding: document, as: UTF8.self))
    }
    return 0
}

// Mutating a name keeps the document valid. A reader-only round trip can be stable even
// when the first parse silently invented vertices or lost the distinction between names.
private func checkIdentifier(_ name: String) {
    let other = name + "x"
    let graph = InlineGraph<String, SimpleEdge<String>>(edges: [(name, name), (name, other), (name, other)])
    let formatter = GraphFormatter()
    var restored = AdjacencyList()
    do {
        let text = try formatter.string(from: graph, using: .dot(directed: true))
        try formatter.read(text, using: .dot(), into: &restored)
    } catch {
        fatalError("DOT failed to round-trip \(name.debugDescription): \(error)")
    }
    let vertices = Array(restored.vertices())
    let positions = Dictionary(uniqueKeysWithValues: vertices.enumerated().map { ($1, $0) })
    let rows = vertices.map { v in
        restored.outgoingEdges(of: v).compactMap { restored.destination(of: $0).flatMap { positions[$0] } }.sorted()
    }
    guard rows == [[0, 1, 1], []], restored.edgeCount == 3 else {
        fatalError("DOT name \(name.debugDescription) expected [[0, 1, 1], []], got \(rows)")
    }
}

private func check<W: SerializationFormat, R: DeserializationFormat>(_ document: Data, write: W, read: R)
where W.G == AdjacencyList, R.G == AdjacencyList {
    let formatter = GraphFormatter()
    var first = AdjacencyList()
    guard (try? formatter.read(document, using: read, into: &first)) != nil else { return }
    let text: String
    do { text = try formatter.string(from: first, using: write) } catch { fatalError("cannot write a graph it read: \(error)") }
    var second = AdjacencyList()
    do { try formatter.read(text, using: read, into: &second) } catch { fatalError("rejects its own output: \(error)\n\(text)") }
    precondition(second.vertexCount == first.vertexCount, "round trip changed the vertex count")
    precondition(second.edgeCount == first.edgeCount, "round trip changed the edge count")
    let again = try? formatter.string(from: second, using: write)
    precondition(again == text, "rendering is not a fixed point:\n\(text)\n---\n\(again ?? "<error>")")
}

/// SwiftPM renames an executable's entry point, so libFuzzer's own `main` is never linked.
/// This entry point hands the arguments to libFuzzer's driver instead.
@main
enum FuzzReadersMain {
    static func main() {
        var argc = CommandLine.argc
        var argv = CommandLine.unsafeArgv
        exit(runFuzzerDriver(&argc, &argv) { data, size in fuzzReaders(UnsafeRawPointer(data), size) })
    }
}

@_silgen_name("LLVMFuzzerRunDriver")
func runFuzzerDriver(
    _ argc: UnsafeMutablePointer<CInt>,
    _ argv: UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>>,
    _ callback: @convention(c) (UnsafePointer<UInt8>?, Int) -> CInt
) -> CInt
