# Run the examples

Open `Examples/Package.swift` in Xcode and choose the TrailMap or ShiftPlanner scheme. Or use Swift 6.2 or newer and run the commands below from the repository root. Both clients use the local checkout. The examples package enables only the GridGraph and Optimization traits.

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

## Check the results

```sh
swift test --package-path Examples -Xswiftc -warnings-as-errors
```
