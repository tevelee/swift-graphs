#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import PropertyBased
    import Testing

    @Suite(.replaySeed)
    struct DominatorProperties {
        @Test func dominanceMatchesEverySimpleEntryPath() async {
            let entries = GraphGen.vertex.array(of: 0 ... 9)
            await propertyCheck(count: iterations, input: GraphGen.graph(), entries) { spec, raw in
                check(spec, entries: raw.map { $0 % spec.vertexCount })
            }
        }

        @Test func joinsAndCyclesKeepOnlyUnavoidableVertices() {
            func checkRows(_ rows: [[Int]], entries: [Int]) {
                let arcs = rows.enumerated().flatMap { source, targets in
                    targets.map { Arc(source: source, target: $0, weight: 1) }
                }
                check(GraphSpec(vertexCount: rows.count, arcs: arcs), entries: entries)
            }
            checkRows([[1, 2], [3], [3], []], entries: [0])
            checkRows([[1, 3], [2], [3], [2]], entries: [0])
            checkRows([[2], [2], []], entries: [1, 0, 1])
            checkRows([[1, 1], [2], [0, 2], []], entries: [0, 2, 0, 3])
        }

        private func check(_ spec: GraphSpec, entries: [Int]) {
            // Erasing a cycle cannot introduce a new vertex. A path avoiding
            // any given vertex therefore has a simple path that avoids it too.
            var rows = Array(repeating: Set<Int>(), count: spec.vertexCount)
            for arc in spec.arcs { rows[arc.source].insert(arc.target) }
            var common: [Int: [Int]] = [:]
            func visit(_ vertex: Int, path: [Int]) {
                let route = path + [vertex]
                common[vertex] = common[vertex]?.filter { route.contains($0) } ?? route
                for next in rows[vertex] where !route.contains(next) {
                    visit(next, path: route)
                }
            }
            for entry in Set(entries) { visit(entry, path: []) }

            let built = Built(spec)
            let context = Comment(rawValue: "\(spec.listing), entries \(entries), seed \(Replay.currentSeed ?? "unknown")")
            guard let forest = built.graph.dominatorForest(from: entries.map { built.vertices[$0] }) else {
                Issue.record("Missing dominator forest, \(context.rawValue)")
                return
            }
            #expect(Set(forest.vertices().map(built.id)) == Set(common.keys), context)
            for vertex in spec.vertices {
                let key = built.vertices[vertex]
                let chain = forest.tree(containing: key)?.path(to: key)?.vertices.map(built.id)
                #expect(chain == common[vertex], context)
            }
        }
    }
#endif
