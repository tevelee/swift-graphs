import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct OwnershipTests {
    @Test func successorVisitorStaysInScope() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = reachableVertices(from: 0) { vertex, visit in
                    if vertex == 0 { visit(1) }
                }
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() -> () -> Void {
                var later: () -> Void = {}
                _ = reachableVertices(from: 0) { _, visit in
                    later = { visit(1) }
                }
                return later
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() -> () -> Void {
                var later: () -> Void = {}
                _ = reachableVertices(from: 0) { _, visit in
                    later = { visit(1) }
                            ˄
                            ╰─ error: escaping closure captures non-escaping value
                              ˄
                              ╰─ note: captured here
                }
                return later
            }
            """
        }
    }

    @Test func captureACopyOfThePropertyMap() async {
        await assertCompilation {
            #"""
            import Graphs
            func run(_ rows: inout [Int]) -> () -> Int {
                rows.withPropertyMap(for: \.self) { map in
                    { [map] in map[0] }
                }
            }
            """#
        } diagnostics: {
            ""
        }

        await assertCompilation {
            #"""
            import Graphs
            func run(_ rows: inout [Int]) -> () -> Int {
                rows.withPropertyMap(for: \.self) { map in
                    { map[0] }
                }
            }
            """#
        } diagnostics: {
            #"""
            import Graphs
            func run(_ rows: inout [Int]) -> () -> Int {
                rows.withPropertyMap(for: \.self) { map in
                                                    ˄
                                                    ╰─ note: parameter 'map' is declared 'inout'
                    { map[0] }
                    ˄
                    ╰─ error: escaping closure captures 'inout' parameter 'map'
                         ˄
                         ╰─ note: captured here
                }
            }
            """#
        }
    }

    @Test func useTheMapDuringWriteback() async {
        await assertCompilation {
            #"""
            import Graphs
            func run() {
                var xs = [1]
                xs.withPropertyMap(for: \.self) { map in map[0] += 1 }
            }
            """#
        } diagnostics: {
            ""
        }

        await assertCompilation {
            #"""
            import Graphs
            func run() {
                var xs = [1]
                xs.withPropertyMap(for: \.self) { map in map[0] = xs[0] + 1 }
            }
            """#
        } diagnostics: {
            #"""
            import Graphs
            func run() {
                var xs = [1]
                xs.withPropertyMap(for: \.self) { map in map[0] = xs[0] + 1 }
                ˄
                ╰─ error: overlapping accesses to 'xs', but modification requires exclusive access; consider copying to a local variable [#ExclusivityViolation]
                                                                    ˄
                                                                    ╰─ note: conflicting access is here
            }
            """#
        }
    }

    @Test func observeSearchWithLocalState() async {
        await assertCompilation {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>) -> Int {
                var count = 0
                _ = Array(graph.search(from: 0, using: .bfs().observing { _ in count += 1 }))
                return count
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>, count: inout Int) {
                _ = graph.search(from: 0, using: .bfs().observing { _ in count += 1 })
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>, count: inout Int) {
                                                        ˄
                                                        ╰─ note: parameter 'count' is declared 'inout'
                _ = graph.search(from: 0, using: .bfs().observing { _ in count += 1 })
                                                                  ˄
                                                                  ╰─ error: escaping closure captures 'inout' parameter 'count'
                                                                         ˄
                                                                         ╰─ note: captured here
            }
            """
        }
    }

    @Test func captureTheFilterValue() async {
        await assertCompilation {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>, goal: inout Int) {
                _ = graph.filterVertices { [goal] in $0 != goal }
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>, goal: inout Int) {
                _ = graph.filterVertices { $0 != goal }
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>, goal: inout Int) {
                                                        ˄
                                                        ╰─ note: parameter 'goal' is declared 'inout'
                _ = graph.filterVertices { $0 != goal }
                                         ˄
                                         ╰─ error: escaping closure captures 'inout' parameter 'goal'
                                                 ˄
                                                 ╰─ note: captured here
            }
            """
        }
    }

    @Test func readASnapshotWhileRemovingEdges() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                var g = WeightedGraph<Int, UInt> { (0, 1, 1) }
                g.removeEdges { [g] edge, _ in g.source(of: edge) == 0 }
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() {
                var g = WeightedGraph<Int, UInt> { (0, 1, 1) }
                g.removeEdges { edge, _ in g.source(of: edge) == 0 }
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() {
                var g = WeightedGraph<Int, UInt> { (0, 1, 1) }
                g.removeEdges { edge, _ in g.source(of: edge) == 0 }
                ˄
                ╰─ error: overlapping accesses to 'g', but modification requires exclusive access; consider copying to a local variable [#ExclusivityViolation]
                                           ˄
                                           ╰─ note: conflicting access is here
            }
            """
        }
    }
}
