#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct DominatorIncidenceTests {
        private final class Input: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int

            let links = [(0, 1), (0, 2), (1, 2), (2, 1), (2, 2), (0, 1), (3, 2), (4, 5)]
            var rows: [Int] = []
            var sources: [Int] = []
            var destinations: [Int] = []
            var interrupt: String?
            var invalid: String?

            func outgoingEdges(of vertex: Int) -> [Int] {
                rows.append(vertex)
                return links.indices.filter { links[$0].0 == vertex }
            }

            func source(of edge: Int) -> Int? {
                sources.append(edge)
                if interrupt == "source" { withUnsafeCurrentTask { $0?.cancel() } }
                if edge == 2 {
                    if invalid == "missing source" { return nil }
                    if invalid == "wrong source" { return 0 }
                }
                return links[edge].0
            }

            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                if interrupt == "destination" { withUnsafeCurrentTask { $0?.cancel() } }
                if invalid == "missing destination", edge == 2 { return nil }
                return links[edge].1
            }
        }

        @Test(arguments: [false, true])
        func refinementUsesOnlySavedEndpoints(observed: Bool) throws {
            let input = Input()
            var examined: [Int] = []
            let entries = [0, 3, 0]
            let result: DominatorForest<Int>?
            if observed {
                result = input.dominatorForest(from: entries, using: .iterative().observing(.edgeExamined) { examined.append($0) })
            } else {
                result = input.dominatorForest(from: entries)
            }
            let forest = try #require(result)
            #expect(forest.vertexCount == 4)
            #expect(forest.treeCount == 4)
            #expect(input.rows.sorted() == [0, 1, 2, 3])
            #expect(input.sources.sorted() == Array(0 ... 6))
            #expect(input.destinations.sorted() == Array(0 ... 6))
            #expect(examined == (observed ? [0, 1, 5, 2, 3, 4, 6] : []))
        }

        @Test(arguments: ["missing source", "wrong source", "missing destination"])
        func inconsistentIncidencesCannotDefineDominance(_ fault: String) {
            let input = Input()
            input.invalid = fault
            #expect(input.dominatorTree(from: 0) == nil)
        }

        @Test(arguments: ["before", "source", "destination"])
        func cancellationStopsBeforeTheNextEntry(_ stop: String) async throws {
            try await Task {
                let input = Input()
                input.interrupt = stop
                let graph = try input.withTaskCancellation { $0 }
                var entries: [Int] = []
                let roots = [0, 3].lazy.map { vertex in
                    entries.append(vertex)
                    return vertex
                }
                if stop == "before" { withUnsafeCurrentTask { $0?.cancel() } }
                let forest = graph.dominatorForest(from: roots)
                #expect(forest == nil)
                #expect(entries == (stop == "before" ? [] : [0]))
                #expect(input.rows == entries)
                #expect(input.destinations == (stop == "before" ? [] : [0]))
                #expect(input.sources == (stop == "source" ? [0] : []))
            }.value
        }
    }
#endif
