import Algorithms
import Foundation
import Graphs

/// Advent of Code 2024, Day 23. https://adventofcode.com/2024/day/23
@main
struct LANParty {
    static let demo = """
        ta-ax
        ta-by
        ta-cz
        ax-by
        ax-cz
        by-cz
        ax-dw
        dw-ta
        """

    struct InputError: Error, CustomStringConvertible {
        let description: String
    }

    static func solve(_ input: String) throws -> (triangles: Int, password: String) {
        let links = try input.split(whereSeparator: \.isNewline).map { line in
            guard let match = line.wholeMatch(of: /([a-z]{2})-([a-z]{2})/), match.1 != match.2 else {
                throw InputError(description: "Expected a link between two computers like aa-bb, got '\(line)'.")
            }
            return (String(match.1), String(match.2))
        }

        // Clique detection treats each link as undirected, so store it just once.
        let network = InlineGraph(edges: links)
        let groups = network.findCliques()

        // A triangle can belong to several maximal cliques. Sort before taking triples
        // so the same three computers always have the same order in the set.
        var triangles: Set<[String]> = []
        for group in groups.cliques {
            let triples = group.sorted().combinations(ofCount: 3)
            for triple in triples where triple.contains(where: { $0.hasPrefix("t") }) {
                triangles.insert(triple)
            }
        }

        let passwords = groups.maximumCliques.map { $0.sorted().joined(separator: ",") }
        guard let password = passwords.min() else {
            throw InputError(description: "Supply at least one connection.")
        }
        return (triangles.count, password)
    }

    static func main() {
        do {
            let result = try solve(readInput())
            print("Part 1: \(result.triangles)")
            print("Part 2: \(result.password)")
        } catch {
            FileHandle.standardError.write(Data("LANParty: \(error)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func readInput() throws -> String {
        let arguments = CommandLine.arguments.dropFirst()
        guard let path = arguments.first else { return demo }
        guard arguments.count == 1 else { throw InputError(description: "Usage: LANParty [input.txt | -]") }
        if path == "-" {
            return String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
        }
        return try String(contentsOfFile: path, encoding: .utf8)
    }
}
