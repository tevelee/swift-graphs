#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Graphs
    import Testing

    struct EulerianCancellationTests {
        @Test(arguments: ["before", "listing", "edge", "destination", "added", "backtrack", "output"])
        func stopsAtTheCancellingCallback(stop: String) async {
            await Task {
                let input = SinglePassEulerianTests.trail
                var calls: [String] = []
                func record(_ call: String) {
                    calls.append(call)
                    if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                input.onRead = { _ in record("destination") }
                let result = try? input.withTaskCancellation { graph in
                    record("before")
                    let path = graph.eulerian.path(
                        using: .hierholzer().observing { event in
                            switch event {
                                case .vertexExamined: record("listing")
                                case .edgeExamined: record("edge")
                                case .vertexAddedToPath: record("added")
                                case .vertexBacktracked: record("backtrack")
                                case .edgeAddedToPath: record("output")
                            }
                        }
                    )
                    #expect(path == nil)
                    return path != nil
                }
                #expect(result == nil)
                #expect(calls.last == stop && calls.filter { $0 == stop }.count == 1)
                if stop == "before" { #expect(input.listings == 0) }
                let plain = SinglePassEulerianTests.trail
                #expect(plain.eulerian.path()?.edges == [0, 2, 1, 3, 4])
            }.value
        }
    }
#endif
