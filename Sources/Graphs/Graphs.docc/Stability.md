# What stays stable between releases

From 1.0, the source compatibility promise covers both libraries, `Graphs` and `GraphsSwiftUI`. It applies to the graph operations you call, the public protocols you implement and the diagram views and layouts you use. Five algorithm families have a shorter migration period.

## Version numbers

Swift Graphs follows [semantic versioning](https://semver.org).

| Release | Example | What can change |
| --- | --- | --- |
| Patch | 1.2.0 to 1.2.1 | Fixes and faster code. Your code keeps compiling. |
| Minor | 1.2.1 to 1.3.0 | New API and deprecations. Your code keeps compiling, possibly with new warnings. [Five families](<doc:Stability#Families-that-are-still-changing>) are the exception. |
| Major | 1.3.0 to 2.0.0 | API can be removed or renamed. <doc:Migration> lists each change. |

The rules below apply from 1.0 on. Before that, a minor release can also remove or rename API without deprecating it first, and <doc:Migration> lists each change. Depend on a single minor version with `.upToNextMinor(from:)` until then.

## Changes that can arrive in a minor release

- A new overload, type, protocol, conformance or package trait.
- A new requirement on a public protocol, with a default implementation.
- A new event in an algorithm's `Event` type. End a `switch` over events with `default`.
- A different default strategy for an operation, if it answers the same question. Pass `using:` to keep a particular algorithm.
- A different choice among equally good answers, such as two shortest paths with the same cost. Where the documentation promises an order, the order stays.
- A corrected answer where the old one was wrong.

Build both libraries from source with your app. Neither library promises a stable binary interface.

## What the promise leaves out

- Declarations whose names start with an underscore.
- The text of `description` and of error messages, and the exact events an algorithm emits.
- The number a random generator seed leads to.
- Development tools in this repository, such as the verification and benchmark packages.

## Families that are still changing

The following families can still change in a minor release. The exception follows the API you use. For example, enabling `Routing` also enables `Pathfinding`. Your timetable queries use the shorter migration period, while your Dijkstra queries keep the usual guarantee. The same distinction applies with `Full` and on older Swift toolchains that include every family.

| Package trait | Contents |
| --- | --- |
| `Routing` | Timetables, Pareto paths, anytime and incremental planning, landmarks and agent schedules |
| `Tours` | Eulerian and Hamiltonian paths and cycles, Dirac and Ore conditions |
| `Cliques` | Maximal clique enumeration and collection with Bron–Kerbosch |
| `Isomorphism` | Graph comparison and vertex mappings with VF2 and Weisfeiler–Lehman |
| `Generation` | Random graph generators |

A change there still gets an entry in <doc:Migration>, and a renamed declaration stays available as deprecated for at least one minor release. If your app cannot take such a change, depend on a single minor version with `.upToNextMinor(from:)`. A later minor release can move a family to the full promise.

## Deprecations

From 1.0 on, replaced API is first marked `deprecated`, with the new name in the message so that Xcode can offer a fix. Outside the families above it keeps working until the next major release. A deprecation always comes with an entry in <doc:Migration>.

## Swift and platform versions

The package manifest lists the minimum Swift tools version and deployment targets. CI builds each supported Swift version. A minor release can raise either minimum.

SwiftPM considers the tools version when choosing a package version. It checks deployment targets after choosing one. For example, an app that supports macOS 13 can resolve a dependency that requires macOS 14 and then fail to build. To keep supporting macOS 13, use `.upToNextMinor(from:)` with a compatible release and review the deployment targets before moving to the next minor version.

## How the promise is checked

The release comparison checks public declarations and runs small client programs against both versions. It flags removed or changed declarations and increases in minimum deployment targets for review. Pull requests that affect the API run the Linux comparison for `Graphs`. The macOS comparison on `main` also covers `GraphsSwiftUI` and platform-specific declarations in `Graphs`. Read [how the comparison works](https://github.com/tevelee/swift-graphs/blob/main/Verification/Compatibility/README.md).
