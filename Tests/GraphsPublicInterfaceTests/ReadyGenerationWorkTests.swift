#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ReadyGenerationWorkTests {
        private final class Probe {
            var hashes = 0
            var cancelDuringRanking = false
        }

        private struct Job: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                probe.hashes += 1
                // Ignore the outgoing row lookup for the final released job.
                if probe.cancelDuringRanking, id != 1 {
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                hasher.combine(id)
            }
        }

        @Test(arguments: [false, true])
        func rootsAndSingletonsNeedNoExtraHashing(chain: Bool) {
            let probe = Probe()
            let jobs = (0 ..< 256).map { Job(id: $0, probe: probe) }
            let graph = InlineGraph(vertices: jobs) { job -> [Job] in
                guard chain, job.id + 1 < jobs.count else { return [] }
                return [jobs[job.id + 1]]
            }

            // FIFO Kahn performs the same scan and releases without ranking vertices.
            probe.hashes = 0
            let fifo = graph.topologicalSort(using: .kahn())
            let scanAndRelease = probe.hashes
            probe.hashes = 0
            let batches = Array(graph.lazy.topologicalGenerations())
            let hashes = probe.hashes
            #expect(batches.count == (chain ? jobs.count : 1))
            #expect(Array(batches.joined()) == fifo.sortedVertices)
            #expect(hashes <= scanAndRelease)
        }

        @Test func cancellationDuringRankingDiscardsTheBatch() async {
            await Task {
                let probe = Probe()
                let jobs = (0 ... 2).map { Job(id: $0, probe: probe) }
                let graph = InlineGraph(vertices: jobs) { job -> [Job] in
                    job.id == 0 ? [jobs[2], jobs[1]] : []
                }
                let result = try? graph.withTaskCancellation { view in
                    let batches = view.lazy.topologicalGenerations().observing { event in
                        if case .vertexFinished(let job) = event, job.id == 1 {
                            probe.cancelDuringRanking = true
                        }
                    }
                    let rows = Array(batches)
                    #expect(rows == [[jobs[0]]])
                    return rows
                }
                #expect(result == nil)
            }.value
        }
    }
#endif
