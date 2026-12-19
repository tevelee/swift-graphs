#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import GraphChecks
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct ScheduleProperties {
        @Test func singlePassSchedulesMatchLegalPairsOfWalks() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 12)) { extra in
                // The two trips share a junction. Extra edges can offer a bypass.
                var spec = extra
                spec.vertexCount = max(5, spec.vertexCount)
                for (u, v) in [(0, 2), (1, 2), (2, 3), (2, 4)] {
                    spec.arcs.append(Arc(source: u, target: v, weight: 1))
                }

                // The first agent must leave immediately. The second may not
                // wait at its goal on tick three, even after an earlier visit.
                func permits(_ agent: Int, _ from: Int, _ to: Int, _ tick: Int) -> Bool {
                    if agent == 0 { return tick != 1 || from != to }
                    return tick != 3 || from != 4 || to != 4
                }
                func walks(_ agent: Int) -> [[Int]] {
                    var paths = [[agent]]
                    for tick in 1 ... 3 {
                        paths = paths.flatMap { path -> [[Int]] in
                            let u = path[tick - 1]
                            var moves = Set(spec.arcs.compactMap { $0.source == u ? $0.target : nil })
                            moves.insert(u)
                            return moves.filter { permits(agent, u, $0, tick) }.map { path + [$0] }
                        }
                    }
                    return paths.filter { $0.last == agent + 3 }
                }

                func compatible(_ a: [Int], _ b: [Int]) -> Bool {
                    for t in 1 ... 3 {
                        if a[t] == b[t] { return false }
                        if a[t] == b[t - 1] && a[t - 1] == b[t] { return false }
                    }
                    return true
                }
                let second = walks(1)
                var legal: Set<[[Int]]> = []
                for a in walks(0) {
                    for b in second where compatible(a, b) {
                        // Trim only the final waits. Earlier visits can be followed by departures.
                        legal.insert(
                            [a, b].map { path in
                                let arrival = (path.lastIndex { $0 != path[3] } ?? -1) + 1
                                return Array(path[...arrival])
                            }
                        )
                    }
                }
                func cost(_ plan: [[Int]]) -> Int { plan.reduce(0) { $0 + $1.count - 1 } }
                let graph = SinglePassGraph(spec)
                let plan = graph.agentSchedules(
                    for: [(0, 3), (1, 4)],
                    using: .conflictBasedSearch(maximumSteps: 3).allowingMove(permits)
                )
                #expect(!graph.reopened)
                #expect(plan.map(cost) == legal.map(cost).min())
                if let plan { #expect(legal.contains(plan)) }
            }
        }
    }
#endif
