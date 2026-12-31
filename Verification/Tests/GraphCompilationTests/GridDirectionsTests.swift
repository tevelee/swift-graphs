import CompilationTesting
import CompletionTesting
import Foundation
import Testing

#if FULL_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct GridDirectionsTests {
        @Test func movementPresets() async throws {
            let client = """
                import Graphs
                func board(_ moves: GridGraph.Directions = .orthogonal) -> GridGraph {
                    GridGraph(width: 3, height: 3, allowedDirections: moves)
                }
                let moves = GridGraph.Directions.1️⃣
                let grid = board(moves)
                """
            let choices = try completions(in: client).filter { $0.module == "Graphs" }.map(\.baseName)
            for preset in ["horizontal", "vertical", "orthogonal", "diagonal", "all"] {
                #expect(choices.filter { $0 == preset }.count == 1)
                await assertCompilation(message: preset) {
                    client.replacingOccurrences(of: "1️⃣", with: preset)
                } diagnostics: {
                    ""
                }
            }
        }
    }
#endif
