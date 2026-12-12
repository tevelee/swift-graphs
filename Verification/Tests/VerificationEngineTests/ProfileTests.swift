import Foundation
import Testing

@testable import VerificationEngine

@Test func commandLineOverridesAProfileRegardlessOfArgumentOrder() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let profiles = dir.appendingPathComponent("Profiles")
    try FileManager.default.createDirectory(at: profiles, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = profiles.appendingPathComponent("example.json")
    let contents = #"{"examples":5,"candidates":4,"only":["alpha"],"seed":18446744073709551615,"cases":["A"],"timeoutMilliseconds":25,"verbosity":"verbose"}"#
    try Data(contents.utf8).write(to: file)
    let profile = try Options(["--profile", "example"], directory: dir)
    #expect(profile.candidates == 4)
    #expect(profile.seed == .max && profile.only == ["alpha"] && profile.timeoutMilliseconds == 25 && profile.verbosity == .verbose)
    let merged = try Options(["--examples", "2", "--candidates", "1", "--only", "beta", "--profile", file.path, "--cases", "B", "--quiet"], directory: dir)
    #expect(merged.candidates == 1)
    #expect(merged.examples == 2 && merged.only == ["beta"] && merged.casePaths == ["A", "B"] && merged.verbosity == .quiet)
    for invalid in [#"{"exampels":2}"#, #"{"timeoutMilliseconds":0}"#, #"{"examples":-1}"#, #"{"candidates":0}"#, #"{"verbosity":"everything"}"#] {
        try Data(invalid.utf8).write(to: file)
        #expect(throws: Usage.self) { try Options(["--profile", "example"], directory: dir) }
    }
}

@Test func listingAndFilteringCasesUseTheSameSelectionAsReplay() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("examples.json")
    try Data().write(to: file)
    let scenario = VerificationScenario("count", input: Int.self, generate: { _ in 3 }, check: { _, _ in })
    let registry = try ScenarioRegistry([scenario])
    let load = { (_: Data) in
        VerificationSuite(cases: [
            NamedCase(name: "first value", record: Record(operation: "count", input: .integer(1))),
            NamedCase(name: "second value", record: Record(operation: "count", input: .integer(2))),
        ])
    }
    var calls: [JSON] = []
    let execute: Evaluate<JSON> = { _, value in
        calls.append(value)
        return Observation(output: value, issue: nil)
    }
    for list in [true, false] {
        var args = ["--case", "SECOND", "--only", "count", "--cases", file.path]
        if list { args.append("--list-cases") }
        #expect(try run(Options(args), directory: dir, binary: dir, registry: registry, execute: execute, loadSuite: load) == 0)
        #expect(calls == (list ? [] : [.integer(2)]))
    }
    #expect(throws: Usage.self) {
        try run(Options(["--case", "missing", "--cases", file.path]), directory: dir, binary: dir, registry: registry, execute: execute, loadSuite: load)
    }
}
