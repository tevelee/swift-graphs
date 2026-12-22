#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ConcurrentRunTests {
        private actor Log {
            private(set) var started: [String] = []
            private(set) var finished: Set<String> = []
            private(set) var running = 0
            private(set) var mostRunning = 0
            private(set) var startedEarly: [String] = []

            func start(_ job: String, after prerequisites: [String] = []) {
                if !finished.isSuperset(of: prerequisites) { startedEarly.append(job) }
                started.append(job)
                running += 1
                mostRunning = max(mostRunning, running)
            }

            func finish(_ job: String) {
                running -= 1
                finished.insert(job)
            }
        }

        private struct Broken: Error {}

        private let build = InlineGraph(edges: [("Core", "UI"), ("Core", "Network"), ("UI", "App"), ("Network", "App")])

        @Test func everyJobReceivesTheOutputsItWaitedFor() async throws {
            let sizes = try await build.runInTopologicalOrder { module, dependencies in
                module.count + dependencies.values.reduce(0, +)
            }
            #expect(sizes == ["Core": 4, "UI": 6, "Network": 11, "App": 20])
        }

        @Test func onlyDirectPrerequisitesArePassedOn() async throws {
            let inputs = try await build.runInTopologicalOrder { _, dependencies in dependencies.keys.sorted() } as [String: [String]]
            #expect(inputs == ["Core": [], "UI": ["Core"], "Network": ["Core"], "App": ["Network", "UI"]])
        }

        /// UI and Network each wait until the other has started, so the run only ends if they overlap.
        @Test func independentJobsOverlap() async throws {
            let log = Log()
            try await build.runInTopologicalOrder { module in
                await log.start(module)
                if module == "UI" || module == "Network" {
                    while await log.started.count < 3 { await Task.yield() }
                }
                await log.finish(module)
            }
            #expect(await log.mostRunning == 2)
            #expect(await log.finished.count == 4)
        }

        @Test func theLimitIsNeverExceeded() async throws {
            let log = Log()
            let jobs = InlineGraph(vertices: (0 ..< 30).map(String.init), edges: [])
            try await jobs.runInTopologicalOrder(maxConcurrentTasks: 3) { job in
                await log.start(job)
                for _ in 0 ..< 5 { await Task.yield() }
                await log.finish(job)
            }
            #expect(await log.finished.count == 30)
            #expect(await log.mostRunning <= 3)
        }

        /// A job that many others wait for in a chain goes before jobs nothing waits for.
        @Test func theLongestChainStartsFirst() async throws {
            let log = Log()
            let jobs = InlineGraph(vertices: ["Lint", "Docs"], edges: [("Core", "UI"), ("UI", "App")])
            try await jobs.runInTopologicalOrder(maxConcurrentTasks: 1) { job in
                await log.start(job)
                await log.finish(job)
            }
            #expect(await log.started == ["Core", "UI", "Lint", "Docs", "App"])
        }

        @Test func aCycleIsReportedBeforeAnyJobStarts() async throws {
            let log = Log()
            let jobs = InlineGraph(edges: [("Lint", "App"), ("App", "Feed"), ("Feed", "App")])
            do {
                try await jobs.runInTopologicalOrder { job in await log.start(job) }
                Issue.record("The cycle was not reported")
            } catch let error as CyclicGraphError<String> {
                #expect(Set(error.vertices) == ["App", "Feed"])
                #expect(["App → Feed → App", "Feed → App → Feed"].contains { error.description.hasSuffix($0) })
            }
            #expect(await log.started.isEmpty)
        }

        @Test func aFailureStopsTheJobsThatWaitForIt() async throws {
            let log = Log()
            await #expect(throws: Broken.self) {
                try await build.runInTopologicalOrder { module in
                    await log.start(module)
                    if module == "UI" { throw Broken() }
                    if module == "Network" {
                        // Waits for the failure to cancel it.
                        while !Task.isCancelled { await Task.yield() }
                    }
                    await log.finish(module)
                }
            }
            #expect(await !log.started.contains("App"))
        }

        @Test func cancellingTheCallerStopsTheRun() async throws {
            let log = Log()
            let build = build
            let run = Task {
                try await build.runInTopologicalOrder { module in
                    await log.start(module)
                    // Ignores the cancellation on purpose. The next job must not start anyway.
                    while !Task.isCancelled { await Task.yield() }
                    await log.finish(module)
                }
            }
            while await log.started.isEmpty { await Task.yield() }
            run.cancel()
            await #expect(throws: CancellationError.self) { try await run.value }
            #expect(await log.started == ["Core"])
        }

        @Test func parallelEdgesCountOnce() async throws {
            let jobs = InlineGraph(edges: [("A", "B"), ("A", "B"), ("C", "B")])
            let inputs = try await jobs.runInTopologicalOrder { _, dependencies in dependencies.count } as [String: Int]
            #expect(inputs == ["A": 0, "C": 0, "B": 2])
        }

        @Test func anEmptyGraphHasNothingToRun() async throws {
            let jobs = InlineGraph<String, SimpleEdge<String>>(edges: [])
            let outputs = try await jobs.runInTopologicalOrder { job, _ in job.count } as [String: Int]
            #expect(outputs.isEmpty)
        }

        @Test func randomJobsNeverStartEarly() async throws {
            for limit in [1, 2, 7, .max] {
                let pairs = (0 ..< 120).compactMap { _ -> (String, String)? in
                    let (a, b) = (Int.random(in: 0 ..< 40), Int.random(in: 0 ..< 40))
                    return a == b ? nil : (String(min(a, b)), String(max(a, b)))
                }
                let jobs = InlineGraph(vertices: (0 ..< 40).map(String.init), edges: pairs)
                let prerequisites = Dictionary(grouping: pairs, by: \.1).mapValues { $0.map(\.0) }
                let log = Log()
                try await jobs.runInTopologicalOrder(maxConcurrentTasks: limit) { job in
                    await log.start(job, after: prerequisites[job, default: []])
                    await Task.yield()
                    await log.finish(job)
                }
                #expect(await log.startedEarly.isEmpty)
                #expect(await log.finished.count == 40)
                #expect(await log.mostRunning <= limit)
            }
        }

        /// The graph does not need to be Sendable, so a view can stay on the main actor.
        @MainActor @Test func aViewCanBeRunFromTheMainActor() async throws {
            var modules = KeyedGraph<String, Int, Void>()
            for (name, version) in [("App", 1), ("Core", 4)] { modules[name] = version }
            modules.addEdge(from: "App", to: "Core", value: ())
            var hidden = 0
            let view = modules.reversed().filterVertices { _ in
                hidden += 1
                return true
            }
            let order = try await view.runInTopologicalOrder { _, dependencies in dependencies.count } as [String: Int]
            #expect(order == ["Core": 0, "App": 1])
            #expect(hidden > 0)
        }
    }
#endif
