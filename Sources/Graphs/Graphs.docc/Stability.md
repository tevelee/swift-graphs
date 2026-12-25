# What stays stable between releases

Find out which updates you can take without changing your code.

## Version numbers

Swift Graphs follows [semantic versioning](https://semver.org).

| Release | Example | What can change |
| --- | --- | --- |
| Patch | 1.2.0 to 1.2.1 | Fixes and faster code. Your code keeps compiling. |
| Minor | 1.2.1 to 1.3.0 | New API and deprecations. Your code keeps compiling, possibly with new warnings. [Three families](<doc:Stability#Families-that-are-still-changing>) are the exception. |
| Major | 1.3.0 to 2.0.0 | API can be removed or renamed. <doc:Migration> lists each change. |

The rules below apply from 1.0 on. Before that, a minor release can also remove or rename API without deprecating it first, and <doc:Migration> lists each change. Depend on a single minor version with `.upToNextMinor(from:)` until then.

## Changes that can arrive in a minor release

- A new overload, type, protocol, conformance or package trait.
- A new requirement on a public protocol, with a default implementation.
- A new event in an algorithm's `Event` type. End a `switch` over events with `default`.
- A different default strategy for an operation, if it answers the same question. Pass `using:` to keep a particular algorithm.
- A different choice among equally good answers, such as two shortest paths with the same cost. Where the documentation promises an order, the order stays.
- A corrected answer where the old one was wrong.

The library promises source compatibility. It does not promise a stable binary interface, so build it from source together with your app.

## What the promise leaves out

- Declarations whose names start with an underscore.
- The text of `description` and of error messages, and the exact events an algorithm emits.
- The number a random generator seed leads to.
- Tools in this repository outside the `Graphs` product, such as `Verification` and `PropertyTesting`.

## Families that are still changing

Three families are newer than the rest and can still change in a minor release:

| Package trait | Contents |
| --- | --- |
| `Routing` | Timetables, Pareto paths, anytime and incremental planning, landmarks and agent schedules |
| `Advanced` | Isomorphism, cliques, Eulerian and Hamiltonian paths |
| `Generation` | Random graph generators |

A change there still gets an entry in <doc:Migration>, and a renamed declaration stays available as deprecated for at least one minor release. If your app cannot take such a change, depend on a single minor version with `.upToNextMinor(from:)`. A later minor release can move a family to the full promise.

## Deprecations

From 1.0 on, replaced API is first marked `deprecated`, with the new name in the message so that Xcode can offer a fix. Outside the families above it keeps working until the next major release. A deprecation always comes with an entry in <doc:Migration>.

## Swift and platform versions

The package manifest names the oldest Swift version and operating systems that Swift Graphs supports, and CI builds each supported Swift version. Support for the oldest ones can end in a minor release. SwiftPM then keeps giving older toolchains the last version that supports them, so an update never breaks their build.

## How the promise is checked

Every pull request is compared with the latest release. A removed or changed declaration fails the check until it is reviewed, and small client programs are compiled against both versions. Read [how the comparison works](https://github.com/tevelee/swift-graphs/blob/main/Verification/Compatibility/README.md).
