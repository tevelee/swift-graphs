#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct HamiltonianCancellationTests {
        typealias Input = SinglePassHamiltonianTests.Input

        @Test(arguments: [false, true])
        func cancellationAtCycleClosureDiscardsTheTour(inObserver: Bool) async {
            await Task {
                let input = Input([0, 1], [(0, 1), (1, 0)])
                var added: [Int] = []
                input.onRead = { edge in
                    if edge == 1 && !inObserver { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? input.withTaskCancellation { graph in
                    let cycle = graph.hamiltonian.cycle(
                        using: .backtracking().observing { event in
                            guard case .vertexAddedToPath(let vertex) = event else { return }
                            added.append(vertex)
                            if inObserver && added.count == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                    #expect(cycle == nil)
                    return cycle != nil
                }
                #expect(result == nil)
                #expect(added == (inObserver ? [0, 1, 0] : [0, 1]))
                #expect(input.rows == [0, 1])
            }.value
        }

        @Test(arguments: ["before", "start", "add", "read", "compare", "examine", "edge", "remove", "backtrack", "finish"])
        func stopsAtTheCancellingCallback(stop: String) async {
            await Task {
                // Both initial arcs to 2 reach the target too early. The path via 1 succeeds.
                let arcs = [(0, 2), (0, 2), (0, 1), (1, 2)]
                let input = Input([0, 1, 2], arcs)
                var calls: [String] = []
                func record(_ call: String) {
                    calls.append(call)
                    if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                input.onRead = { _ in record("read") }
                let result = try? input.withTaskCancellation { graph in
                    record("before")
                    if stop == "start" {
                        let path = graph.hamiltonian.path(using: .backtracking().observing { _ in record("start") })
                        #expect(path == nil)
                        return path != nil
                    }
                    var retried = false
                    let path = graph.hamiltonian.path(
                        from: 0,
                        to: 2,
                        using: .backtracking().orderingCandidates { a, b in
                            record("compare")
                            return a > b
                        }.observing { event in
                            switch event {
                                case .vertexExamined: record("examine")
                                case .edgeExamined: record("edge")
                                case .vertexAddedToPath(let vertex):
                                    if vertex == 1 { retried = true }
                                    record(vertex == 2 && retried ? "finish" : "add")
                                case .vertexRemovedFromPath: record("remove")
                                case .vertexBacktracked: record("backtrack")
                            }
                        }
                    )
                    #expect(path == nil)
                    return path != nil
                }
                #expect(result == nil)
                #expect(calls.last == stop && calls.filter { $0 == stop }.count == 1)
                if stop == "before" { #expect(input.listings == 0) }
                if ["before", "start", "add"].contains(stop) { #expect(input.rows.isEmpty) }
                if stop == "read" { #expect(input.reads == [0]) }
                let plain = Input([0, 1, 2], arcs)
                #expect(plain.hamiltonian.path(from: 0, using: .backtracking())?.vertices == [0, 1, 2])
            }.value
        }
    }
#endif
