# Does a test notice the wrong answer?

Run `Verification/Mutations/run --output detection.json` from the repository root with Swift 6.3 and Python 3.
The [workflow](../../.github/workflows/mutations.yml) keeps a report per revision for 30 days.
Compare the same fault IDs across runs. Adding a new ID changes the denominator.

The [catalog](faults.json) describes seven deliberate changes to the library.
The runner copies the Swift package to temporary storage and builds all the switches once.
A control run requires every selected test to pass. Each subsequent process enables exactly one switch.
A named Swift Testing failure in the test report detects a fault. A passing run means it survived.
Missing tests, build errors, crashes and timeouts fail the check without scoring a detection.
The working tree and the distributed library never contain the switches.

| Fault | Evidence to require |
| --- | --- |
| Drop a parallel incidence while indexing incoming edges | Reverse traversal retains each distinct edge. |
| Publish tentative costs on interruption | Only settled distances and predecessors remain. |
| Stop at a cost limit before a zero-cost continuation | A free edge can still reach another vertex. |
| Keep a stale predecessor after a cheaper relaxation | The saved route and its cost agree. |
| Omit an isolated vertex when writing JSON | The decoded vertex list includes the isolate. |
| Restart an incremental search | Observers see each expansion once across requests. |
| Return a valid but smaller matching | The verifier rejects a matching with an augmenting path. |

A passing run covers these fault and witness pairs only. The broader
[property tests](../../PropertyTesting/README.md) and [independent verification](../Overview.md)
look for previously unknown failures.

When a source anchor drifts, update it to reproduce the same defect and confirm the failing assertion.
Use a new ID if the behavior changes. For a new case, add a small deterministic regression, select
its full name from `swift test list --enable-all-traits`, and put exactly one `FAULT` condition in
the replacement.

A catalog name such as `Module.Suite/check` selects `check()` only. Keep the labels
for parameterized tests, for example `Module.Suite/check(_:size:)`. Each selected
signature must appear once in the test report. Duplicate or skipped cases make
the run inconclusive, even if another case failed. Check the classifier with `python3 -B Verification/Mutations/test-run`.
