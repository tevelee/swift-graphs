# Run the examples

Open `Examples/Package.swift` in Xcode and choose an executable scheme, or use Swift 6.2 or newer to run the commands below from the repository root. All three apps use the local checkout and include a built-in example.

| App | Problem | Graph APIs |
| --- | --- | --- |
| [TrailMap](#find-a-walk-around-blocked-cells) | Walk around walls | `GridGraph.cells`, `shortestPath` |
| [ShiftPlanner](#assign-shifts-at-the-lowest-total-cost) | Match workers to shifts | `bipartiteView`, `.hungarian(minimizing:)` |
| [LANParty](#solve-lan-party) | Solve Advent of Code 2024, Day 23 | `InlineGraph`, `findCliques`, `maximumCliques` |

The package enables the GridGraph, Optimization and Advanced traits. LANParty also uses [Swift Algorithms](https://github.com/apple/swift-algorithms) to enumerate combinations.

## Find a walk around blocked cells

[TrailMap](Sources/TrailMap/TrailMap.swift) accepts one argument per row. Use `S` for the start, `E` for the exit, `.` for open ground and `#` for a wall. Movement is horizontal or vertical. The grid excludes walls and missing cells in shorter rows. The route with the fewest steps is marked with stars.

```sh
swift run --package-path Examples TrailMap 'S#E' '...'
```

```text
S#E
***
4 steps
```

Try replacing the second row with `'.#.'` to block the return path. Omit the arguments to solve the larger built-in map.

## Assign shifts at the lowest total cost

[ShiftPlanner](Sources/ShiftPlanner/ShiftPlanner.swift) gives each person at most one shift. The program first fills as many shifts as it can, then minimizes the sum of preference costs. Both workers prefer mornings. Giving Ben the morning saves more than giving it to Ada.

```sh
swift run --package-path Examples ShiftPlanner
```

```text
Morning — Ben
Evening — Ada
Total cost 3
```

Pass absent workers by name with `swift run --package-path Examples ShiftPlanner Ben`. The planner will leave a shift unfilled. Edit the offers in the source to change costs or omit a pairing.

## Solve LAN Party

[LANParty](Sources/LANParty/LANParty.swift) solves both parts of [Advent of Code 2024, Day 23](https://adventofcode.com/2024/day/23). Each line such as `ta-ax` links two computers in both directions. The built-in network has five computers.

```mermaid
graph LR
    dw --- ta
    dw --- ax
    ta --- ax
    ta --- by
    ta --- cz
    ax --- by
    ax --- cz
    by --- cz
    classDef party fill:#ccfbf1,stroke:#0d9488,color:#134e4a
    class ta,ax,by,cz party
```

```sh
swift run --package-path Examples LANParty
```

```text
Part 1: 4
Part 2: ax,by,cz,ta
```

One clique search supplies both answers. `findCliques()` uses Bron–Kerbosch and treats each connection as undirected.

```swift
let network = InlineGraph(edges: links)
let groups = network.findCliques()
```

**Part 1** counts triangles with at least one computer whose name starts with `t`. A *maximal* clique is a group you can’t extend. The four highlighted computers form one maximal clique, but they contain three qualifying triangles. The fourth triangle is `ta,ax,dw`. The app takes triples from each maximal clique and deduplicates them because cliques can overlap.

**Part 2** needs a *maximum* clique, the largest fully connected group. Sort its names and join them with commas. If several groups tie, the app picks the alphabetically first password.

To try your own input, pass a file path or use `-` to read standard input.

```sh
swift run --package-path Examples LANParty input.txt
swift run --package-path Examples LANParty - < input.txt
```

## Check the results

```sh
swift test --package-path Examples -Xswiftc -warnings-as-errors
```
