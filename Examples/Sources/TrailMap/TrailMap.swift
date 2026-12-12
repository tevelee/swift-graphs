import Graphs

@main
struct TrailMap {
    enum MapError: Error { case expectedOneStartAndOneExit }

    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let map = arguments.isEmpty ? ["S..#..", "##.#..", "...#..", ".###.#", ".....E"] : arguments
        do {
            for line in try solve(map) { print(line) }
        } catch {
            print("Supply one row per argument with one S and one E on the map.")
        }
    }

    static func solve(_ rows: [String]) throws -> [String] {
        var cells = rows.map { Array($0) }
        let trails = GridGraph.cells(in: cells) { $0 != "#" }
        let starts = trails.vertices().filter { cells[$0.y][$0.x] == "S" }
        let exits = trails.vertices().filter { cells[$0.y][$0.x] == "E" }
        guard starts.count == 1, exits.count == 1 else { throw MapError.expectedOneStartAndOneExit }

        guard let route = trails.shortestPath(from: starts[0], to: exits[0]) else { return ["No route"] }
        for step in route.vertices.dropFirst().dropLast() {
            cells[step.y][step.x] = "*"
        }
        let count = route.edges.count
        return cells.map { String($0) } + ["\(count) \(count == 1 ? "step" : "steps")"]
    }
}
