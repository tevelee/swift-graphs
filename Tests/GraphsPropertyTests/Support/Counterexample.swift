import Foundation
import Graphs
import PropertyBased
import Testing

// Failure reports that name everything needed to see and rerun a failed check: the concrete
// representation, the library call, the input graph, expected and actual output, the seed, a
// replay command, and a regression test to paste into Tests/GraphsTests.

// MARK: - Seeds

/// The seed behind the input each running test drew last.
///
/// `GraphGen` generators begin with `Replay.probe`. PropertyBased draws every input of an iteration
/// from one fresh random state, and `zip` runs its generators in order, so the state the probe
/// sees is the seed that regenerates the whole input, including the other generators' values.
///
/// The probe must therefore come from the property's first input. A later input that is also a
/// graph uses `GraphGen.graph(recordsSeed: false)`, or its probe would overwrite the seed with a
/// state from the middle of the draw.
enum Replay {
    private final class Seeds: @unchecked Sendable {
        let lock = NSLock()
        var byTest: [Test.ID: String] = [:]
    }

    private static let seeds = Seeds()

    /// Draws nothing; records the current random state for the running test.
    static var probe: Generator<Void, Shrink.None<Void>> {
        Generator { rng in
            guard let seed = (rng as? Xoshiro)?.currentSeed, let test = Test.current else { return }
            seeds.lock.withLock { seeds.byTest[test.id] = seed }
        }
    }

    /// Draws nothing and records nothing.
    static var skip: Generator<Void, Shrink.None<Void>> { Generator { _ in } }

    /// The seed of the running test's latest input, if its generator has a probe.
    static var currentSeed: String? {
        guard let test = Test.current else { return nil }
        return seeds.lock.withLock { seeds.byTest[test.id] }
    }

    static var requested: String? {
        guard let text = ProcessInfo.processInfo.environment["PROPERTY_SEED"], !text.isEmpty else { return nil }
        return text
    }

    struct InvalidSeed: Error, CustomStringConvertible {
        let description = "PROPERTY_SEED must encode a nonzero 256-bit Xoshiro state."
    }

    /// Accept a bare seed or PropertyBased's `.fixedSeed("…")` hint pasted whole.
    static func generator(for seed: String) throws -> Xoshiro {
        var text = seed
        if let open = text.firstIndex(of: "\""), let close = text.lastIndex(of: "\""), open < close {
            text = String(text[text.index(after: open) ..< close])
        }
        // Xoshiro cannot advance out of the all-zero state.
        guard let rng = Xoshiro(seed: text), rng.currentState != (0, 0, 0, 0) else { throw InvalidSeed() }
        return rng
    }

    /// The shell command that reruns the running test from `seed`.
    static func command(seed: String) -> String {
        let name = (Test.current?.name ?? "GraphsPropertyTests").replacingOccurrences(of: "()", with: "")
        return "GRAPHS_PROPERTY_TESTS=1 PROPERTY_SEED='\(seed)' swift test --enable-all-traits --filter '\(name)'"
    }
}

/// Runs every property of a suite from `PROPERTY_SEED` when it is set, so a reported seed replays
/// the failing input and its shrinking without editing the test. Without the variable it does nothing.
///
/// A replay records an extra issue when the seed no longer fails, for example after a fix.
struct ReplaySeedTrait: SuiteTrait, TestTrait, TestScoping {
    var isRecursive: Bool { true }

    func scopeProvider(for test: Test, testCase: Test.Case?) -> Self? {
        testCase != nil && Replay.requested != nil ? self : nil
    }

    func provideScope(
        for test: Test,
        testCase: Test.Case?,
        performing function: @Sendable () async throws -> Void
    ) async throws {
        guard let seed = Replay.requested else { return try await function() }
        let state = try Replay.generator(for: seed).currentState
        await FixedSeedTrait.fixedSeed(state.0, state.1, state.2, state.3)
            .provideScope(for: test, testCase: testCase, performing: function)
    }
}

extension Trait where Self == ReplaySeedTrait {
    /// Replays the suite's properties from `PROPERTY_SEED` when it is set.
    static var replaySeed: Self { Self() }
}

// MARK: - Reports

/// One failed check on a generated graph.
struct Counterexample {
    /// What went wrong, in one line.
    var summary: String
    /// The concrete library type the check ran on.
    var representation = "AdjacencyList"
    /// The library call as Swift against the rebuilt graph: vertex `i` is `v[i]`, edge weights are
    /// `.property(\.weight)`, and edge `i` of the input list is `e[i]`.
    var call: String
    /// The input graph.
    var spec: GraphSpec
    /// The answer an independent calculation gives.
    var expected: String
    /// The library's answer.
    var actual: String
    /// Optional Swift condition on `result` that the regression test expects, such as `result == nil`.
    var assertion: String?
    /// Replaces the edge-list description of the input, for inputs that are more than a graph.
    var input: String?
    /// Swift lines that build `graph` (and `v`) in the regression test, replacing the default
    /// construction of a `representation` from `spec` with `weight` edge properties.
    var setup: [String]?
    /// Swift lines that run before `let result = call` in the regression test.
    var steps: [String] = []

    /// The report recorded as the issue's comment.
    var report: String {
        var lines = [
            summary,
            "  representation  \(representation)",
            "  call            \(call)",
            "  input           \(input ?? spec.listing)",
            "  expected        \(expected)",
            "  actual          \(actual)",
        ]
        if let seed = Replay.currentSeed {
            lines.append("  seed            \(seed)")
            lines.append("  replay          \(Replay.command(seed: seed))")
        }
        lines.append("  regression test (for Tests/GraphsTests):")
        lines.append(regressionTest.split(separator: "\n", omittingEmptySubsequences: false).map { "      " + $0 }.joined(separator: "\n"))
        return lines.joined(separator: "\n")
    }

    /// A test that rebuilds the input and repeats the call, for Tests/GraphsTests, where the
    /// `weight` edge property is defined.
    var regressionTest: String {
        let name = (Test.current?.name ?? "counterexample").replacingOccurrences(of: "()", with: "")
        var body = ["@Test func \(name)Counterexample() throws {"]
        if let setup {
            body += setup.map { "    " + $0 }
        } else {
            body.append("    var graph = \(representation)()")
            body.append("    let v = (0 ..< \(spec.vertexCount)).map { _ in graph.addVertex() }")
            let usesEdges = call.contains("e[")
            if usesEdges { body.append("    var e: [\(representation).EdgeDescriptor] = []") }
            for arc in spec.arcs {
                let add = "graph.addEdge(from: v[\(arc.source)], to: v[\(arc.target)]) { $0.weight = \(arc.weight) }"
                body.append(usesEdges ? "    e.append(\(add)!)" : "    \(add)")
            }
        }
        body += steps.map { "    " + $0 }
        body.append("    let result = \(call)")
        body.append("    // expected: \(expected)")
        body.append("    // actual:   \(actual)")
        if let assertion { body.append("    #expect(\(assertion))") }
        body.append("}")
        return body.joined(separator: "\n")
    }
}

/// Records `counterexample` as an issue unless `holds`.
func verify(_ holds: Bool, else counterexample: @autoclosure () -> Counterexample, sourceLocation: SourceLocation = #_sourceLocation) {
    guard !holds else { return }
    Issue.record(Comment(rawValue: counterexample().report), sourceLocation: sourceLocation)
}

/// `text` as a Swift string literal.
func swiftLiteral(_ text: String) -> String {
    var result = "\""
    for scalar in text.unicodeScalars {
        switch scalar {
            case "\\": result += "\\\\"
            case "\"": result += "\\\""
            case "\n": result += "\\n"
            case "\r": result += "\\r"
            case "\t": result += "\\t"
            case _ where scalar.value < 0x20 || scalar.value == 0x7F:
                result += "\\u{\(String(scalar.value, radix: 16))}"
            default: result.unicodeScalars.append(scalar)
        }
    }
    return result + "\""
}

extension GraphSpec {
    /// The edge list for a report: `source→target w weight`.
    var listing: String {
        let list = arcs.map { "\($0.source)→\($0.target) w\($0.weight)" }.joined(separator: ", ")
        return "\(vertexCount) vertices; \(list.isEmpty ? "no edges" : list)"
    }
}
