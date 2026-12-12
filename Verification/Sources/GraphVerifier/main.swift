import Foundation
import GraphVerification
import VerificationEngine

do {
    let options = try Options(Array(CommandLine.arguments.dropFirst()))
    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    let binary = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("GraphProbe")
    exit(
        try run(
            options,
            directory: directory,
            binary: binary,
            registry: ScenarioRegistry(graphScenarios()),
            caseDirectories: [directory.appendingPathComponent("Corpus")],
            replayCommand: "Verification/run"
        )
    )
} catch {
    FileHandle.standardError.write(Data("Verification error · \(error)\n".utf8))
    exit(2)
}
