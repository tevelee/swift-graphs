#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ReadyGenerationWorkTests {
        private final class Probe {
            var hashes = 0
            var cancelOnHashOf: Int?
            var hashesAfterCancellation = 0
        }

        private struct Job: Hashable {
            let id: Int
            let probe: Probe

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                probe.hashes += 1
                if Task.isCancelled { probe.hashesAfterCancellation += 1 }
                if id == probe.cancelOnHashOf {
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
            let batches = Array(graph.readyGenerations())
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
                    let batches = view.readyGenerations().observing { event in
                        if case .vertexFinished(let job) = event, job.id == 1 {
                            probe.cancelOnHashOf = 0
                        }
                    }
                    let rows = Array(batches)
                    #expect(rows == [[jobs[0]]])
                    return rows
                }
                #expect(result == nil)
                #expect(probe.hashesAfterCancellation == 0)
            }.value
        }

        @Test func cancellationOnFinishSkipsTheOutgoingRowLookup() async {
            await Task {
                let probe = Probe()
                let jobs = (0 ... 1).map { Job(id: $0, probe: probe) }
                let graph = InlineGraph(vertices: jobs) { job -> [Job] in
                    job.id == 0 ? [jobs[1]] : []
                }
                let result = try? graph.withTaskCancellation { view in
                    view.topologicalSort(
                        using: .kahn().observing { event in
                            if case .vertexFinished = event { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                }
                #expect(result == nil)
                #expect(probe.hashesAfterCancellation == 0)
            }.value
        }

        enum Pass: CaseIterable {
            case roots, priorityLevels, blockedVertices
        }

        @Test(arguments: Pass.allCases)
        func cancellationStopsBufferedPasses(pass: Pass) async {
            await Task {
                let probe = Probe()
                let jobs = (0 ..< 64).map { Job(id: $0, probe: probe) }
                let graph = LazyIncidenceGraph { (job: Job) -> [Job] in
                    if job.id == 63 {
                        // The final row is empty. The next pass looks up the first vertex.
                        if pass == .roots { probe.cancelOnHashOf = 0 }
                        return []
                    }
                    if pass == .blockedVertices { return [job] }
                    return job.id == 0 ? [jobs[1]] : []
                }.withVertices(jobs)

                var cycles = 0
                let result = try? graph.withTaskCancellation { view in
                    view.topologicalSort(
                        using: .kahn().prioritizing { $0.id < $1.id }.observing { event in
                            if case .vertexFinished(let job) = event, job.id == 63 {
                                probe.cancelOnHashOf = 0
                            }
                            if case .cycleDetected = event { cycles += 1 }
                        }
                    )
                }
                #expect(result == nil)
                #expect(probe.hashesAfterCancellation == 0)
                #expect(cycles == 0)
            }.value
        }
    }
#endif
