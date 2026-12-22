import Graphs
import Testing

struct AsyncIncidenceGraphTests {
    private actor Log {
        private(set) var loaded: [Int] = []
        private(set) var loading = 0
        private(set) var mostLoading = 0
        private(set) var cancelled = 0

        func start(_ page: Int) {
            loaded.append(page)
            loading += 1
            mostLoading = max(mostLoading, loading)
        }

        func finish(cancelled wasCancelled: Bool = false) {
            loading -= 1
            if wasCancelled { cancelled += 1 }
        }
    }

    private struct Broken: Error {}

    /// Links between numbered pages. Every load takes a different time, so loads finish out of order.
    private func site(_ links: [[Int]], log: Log) -> AsyncIncidenceGraph<Int, SimpleEdge<Int>> {
        AsyncIncidenceGraph { page in
            await log.start(page)
            for _ in 0 ..< (page * 7) % 5 { await Task.yield() }
            await log.finish()
            return links[page]
        }
    }

    private func randomLinks(pages: Int = 40) -> [[Int]] {
        (0 ..< pages).map { _ in (0 ..< Int.random(in: 0 ... 4)).map { _ in Int.random(in: 0 ..< pages) } }
    }

    @Test func visitsMatchABreadthFirstSearch() async throws {
        for limit in [1, 3, 16] {
            let links = randomLinks()
            let log = Log()
            var visits: [(page: Int, depth: Int, from: Int?)] = []
            for try await visit in site(links, log: log).search(from: 0, maxConcurrentLoads: limit) {
                visits.append((visit.currentVertex, visit.depth, visit.predecessorEdge?.source))
                #expect(visit.outgoingEdges.map(\.destination) == links[visit.currentVertex])
            }
            let expected = Array(LazyIncidenceGraph { (page: Int) in links[page] }.search(from: 0, using: .bfs()))
            #expect(visits.map(\.page) == expected.map(\.currentVertex))
            #expect(visits.map(\.depth) == expected.map { Int($0.depth()) })
            #expect(visits.map(\.from) == expected.map { $0.predecessorEdge(of: $0.currentVertex)?.source })
            #expect(await log.loaded.sorted() == visits.map(\.page).sorted())
            #expect(await log.mostLoading <= limit)
        }
    }

    /// Every page but the home page waits until three are loading, so the search only ends if loads overlap.
    @Test func pagesLoadAtTheSameTime() async throws {
        let log = Log()
        let site = AsyncIncidenceGraph { (page: Int) in
            await log.start(page)
            while page > 0, await log.loaded.count < 4 { await Task.yield() }
            await log.finish()
            return page == 0 ? [1, 2, 3] : []
        }
        var count = 0
        for try await _ in site.search(from: 0, maxConcurrentLoads: 3) { count += 1 }
        #expect(count == 4)
        #expect(await log.mostLoading == 3)
    }

    @Test func pagesAtTheMaximumDepthAreNotLoaded() async throws {
        let log = Log()
        var pages: [Int] = []
        for try await visit in site([[1, 2], [3], [3, 0], [4], []], log: log).search(from: 0, maximumDepth: 2) {
            pages.append(visit.currentVertex)
            #expect(visit.depth < 2 || visit.outgoingEdges.isEmpty)
        }
        #expect(pages == [0, 1, 2, 3])
        #expect(await log.loaded.sorted() == [0, 1, 2])
    }

    @Test func leavingTheLoopCancelsTheOtherLoads() async throws {
        let log = Log()
        let site = AsyncIncidenceGraph { (page: Int) in
            await log.start(page)
            while page > 1, !Task.isCancelled { await Task.yield() }
            await log.finish(cancelled: Task.isCancelled)
            return page == 0 ? [1, 2, 3] : []
        }
        for try await visit in site.search(from: 0, maxConcurrentLoads: 3) {
            if visit.currentVertex == 1 { break }
        }
        while await log.loading > 0 { await Task.yield() }
        #expect(await log.cancelled == 2)
    }

    @Test func aFailedLoadEndsTheSearch() async throws {
        let log = Log()
        let site = AsyncIncidenceGraph { (page: Int) in
            await log.start(page)
            if page == 1 {
                await log.finish()
                throw Broken()
            }
            while page > 1, !Task.isCancelled { await Task.yield() }
            await log.finish(cancelled: Task.isCancelled)
            return page == 0 ? [1, 2, 3] : []
        }
        var iterator = site.search(from: 0, maxConcurrentLoads: 3).makeAsyncIterator()
        #expect(try await iterator.next()?.currentVertex == 0)
        do {
            _ = try await iterator.next()
            Issue.record("The failure was not reported")
        } catch is Broken {}
        while await log.loading > 0 { await Task.yield() }
        #expect(await log.cancelled == 2)
        #expect(try await iterator.next() == nil)
    }

    @Test func cancellingTheCallerEndsTheSearch() async throws {
        let log = Log()
        let site = AsyncIncidenceGraph { (page: Int) in
            await log.start(page)
            while page > 0, !Task.isCancelled { await Task.yield() }
            await log.finish(cancelled: Task.isCancelled)
            return [page + 1, page + 2, page + 3]
        }
        let crawl = Task { try await site.snapshot(from: 0, maxConcurrentLoads: 3) }
        while await log.loading < 3 { await Task.yield() }
        crawl.cancel()
        do {
            _ = try await crawl.value
            Issue.record("The search was not cancelled")
        } catch is CancellationError {}
        while await log.loading > 0 { await Task.yield() }
        #expect(await log.cancelled == 3)
        #expect(await log.loaded.count == 4)
    }

    @Test func thePathHasTheFewestEdges() async throws {
        for _ in 0 ..< 20 {
            let links = randomLinks(pages: 25)
            let path = try await site(links, log: Log()).shortestPath(from: 0, to: 24)
            let expected = LazyIncidenceGraph { (page: Int) in links[page] }.shortestPath(from: 0, to: 24)
            #expect(path == expected)
        }
    }

    @Test func theDestinationIsNotLoaded() async throws {
        let log = Log()
        let path = try await site([[1], [2], []], log: log).shortestPath(from: 0, until: { $0 == 2 }, maxConcurrentLoads: 1)
        #expect(path?.vertices == [0, 1, 2])
        #expect(await log.loaded == [0, 1])

        let here = try await site([[1], []], log: log).shortestPath(from: 0, to: 0)
        #expect(here?.vertices == [0])
        #expect(here?.edges.isEmpty == true)
        #expect(await log.loaded == [0, 1])
    }

    @Test func aPathCanBeOutOfReach() async throws {
        #expect(try await site([[1], [2], []], log: Log()).shortestPath(from: 1, to: 0) == nil)
        #expect(try await site([[1], [2], []], log: Log()).shortestPath(from: 0, to: 2, maximumDepth: 1) == nil)
        #expect(try await site([[1], [2], []], log: Log()).shortestPath(from: 0, to: 2, maximumDepth: 2)?.edges.count == 2)
    }

    @Test func aSnapshotKeepsEveryLinkItLoaded() async throws {
        let links = [[1, 2, 1], [2], [0], [1]]
        let copy = try await site(links, log: Log()).snapshot(from: 0)
        #expect(Array(copy.vertices()) == [0, 1, 2])
        #expect(copy.edges().map { [$0.source, $0.destination] } == [[0, 1], [0, 2], [0, 1], [1, 2], [2, 0]])

        let near = try await site(links, log: Log()).snapshot(from: 0, maximumDepth: 0)
        #expect(Array(near.vertices()) == [0])
        #expect(near.edges().isEmpty)
    }

    @Test func edgesCanCarryTheirOwnData() async throws {
        struct Flight: EdgeProtocol, Sendable {
            var source: String
            var destination: String
            var price: UInt
        }
        let flights =
            AsyncIncidenceGraph { (city: String) in
                city == "BUD" ? [Flight(source: city, destination: "LHR", price: 90), Flight(source: city, destination: "CDG", price: 70)] : []
            } as AsyncIncidenceGraph<String, Flight>
        let known = try await flights.snapshot(from: "BUD")
        #expect(known.edges().map(\.price) == [90, 70])
    }
}
