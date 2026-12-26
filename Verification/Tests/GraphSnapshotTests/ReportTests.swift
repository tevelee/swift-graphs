import Foundation
import InlineSnapshotTesting
import Testing

@testable import VerificationEngine

@Test func failureReport() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    let scenario = VerificationScenario("count", input: Int.self, generate: { _ in 2 }, check: { _, _ in })
    let issue = VerificationEngine.Issue(rule: "incorrect count", expected: .integer(2), actual: .integer(1))
    let failure = Observation(output: issue.actual, issue: issue)
    var report = Report(root: directory, registry: try ScenarioRegistry([scenario]), replayCommand: "Verification/run")
    _ = try report.record(scenario.id, .integer(2), failure, origin: "two edges", seed: nil) { _, _ in failure }
    var row = Row(operation: scenario.id)
    row.recordReplay("two | edges", issue: issue)
    try report.write(directory, seed: nil, rows: [row])
    let markdown = try String(contentsOf: directory.appendingPathComponent("summary.md"), encoding: .utf8)
    // The revision line also contains the local toolchain and timestamp.
    let stable = markdown.components(separatedBy: "\n").map {
        $0.hasPrefix("Library revision ") ? "[revision, toolchain and timestamp]" : $0
    }
    assertInlineSnapshot(of: stable.joined(separator: "\n"), as: .lines, record: .never) {
        """
        # Algorithm verification

        **Failed** · 1 input · 0 passed · 1 failed

        1 of 1 scenarios failed. 1 distinct failing examples.

        1 case replays · 0 generated inputs · 0 reduction probes.

        [revision, toolchain and timestamp]

        ## count — incorrect count

        Input · `2`

        | Expected | Actual |
        |---|---|
        | `2` | `1` |

        - From `two edges` · original input

        Replay from the repository root.

        ```sh
        Verification/run --replay - <<'JSON'
        {"input":2,"operation":"count","version":1}
        JSON
        ```

        ## Fixed cases

        | Result | Scenario | Case |
        |---|---|---|
        | **Failed** · incorrect count | count | two &#124; edges |

        <details><summary>Scenario results (1)</summary>

        | Scenario | Replayed | Generated | Inputs failed | Result |
        |---|---:|---:|---:|---|
        | count | 1 | 0 | 1 | **Failed** |

        </details>

        """
    }
}
