import Foundation
import GraphVerification
import VerificationEngine

do {
    let options = try Options(Array(CommandLine.arguments.dropFirst()))
    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    let binary = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("GraphProbe")
    let registry = try ScenarioRegistry(graphScenarios())
    exit(
        try run(
            options,
            directory: directory,
            binary: binary,
            registry: registry,
            caseDirectories: ["Corpus", "Suites"].map { directory.appendingPathComponent($0) },
            replayCommand: "Verification/run",
            jobSummary: ProcessInfo.processInfo.environment["GITHUB_STEP_SUMMARY"].map { URL(fileURLWithPath: $0) },
            loadSuite: { try GraphSuite.load(from: $0, registry: registry) }
        )
    )
} catch {
    FileHandle.standardError.write(Data("Verification error · \(error)\n".utf8))
    exit(2)
}
