#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct AsyncCheapestPathTests {
        private struct Road: EdgeProtocol, Hashable, Sendable {
            var source: Int
            var destination: Int
            var minutes: UInt
        }

        private actor Log {
            private(set) var loaded: [Int] = []
            private(set) var loading = 0
            private(set) var mostLoading = 0
            private(set) var cancelled = 0

            func start(_ place: Int) {
                loaded.append(place)
                loading += 1
                mostLoading = max(mostLoading, loading)
            }

            func finish(cancelled wasCancelled: Bool = false) {
                loading -= 1
                if wasCancelled { cancelled += 1 }
            }
        }

        private struct Closed: Error {}

        /// Every load takes a different time, so loads finish out of order.
        private func map(_ roads: [Road], log: Log = Log()) -> AsyncIncidenceGraph<Int, Road> {
            AsyncIncidenceGraph(edges: { place in
                await log.start(place)
                for _ in 0 ..< (place * 7) % 5 { await Task.yield() }
                await log.finish()
                return roads.filter { $0.source == place }
            })
        }

        private func road(_ source: Int, _ destination: Int, _ minutes: UInt) -> Road {
            Road(source: source, destination: destination, minutes: minutes)
        }

        private func randomRoads(places: Int) -> [Road] {
            (0 ..< places * 3).map { _ in road(.random(in: 0 ..< places), .random(in: 0 ..< places), .random(in: 0 ... 9)) }
        }

        /// The fewest minutes from every place to a destination, found without the library.
        private func minutesLeft(to destination: Int, places: Int, roads: [Road]) -> [UInt?] {
            var minutes = [UInt?](repeating: nil, count: places)
            minutes[destination] = 0
            for _ in 0 ..< places {
                for road in roads {
                    guard let rest = minutes[road.destination] else { continue }
                    minutes[road.source] = min(minutes[road.source] ?? .max, rest + road.minutes)
                }
            }
            return minutes
        }

        @Test func thePathIsTheCheapest() async throws {
            for round in 0 ..< 60 {
                let places = 20
                let roads = randomRoads(places: places)
                let left = minutesLeft(to: 19, places: places, roads: roads)
                // Any estimate that is never too high is allowed, also one that varies from place to place.
                let estimates = left.map { minutes in minutes.map { UInt.random(in: 0 ... $0) } ?? .random(in: 0 ... 50) }
                let log = Log()
                let limit = [1, 3, 16][round % 3]
                var heuristic: (@Sendable (Int) -> UInt)?
                if round % 2 == 1 { heuristic = { estimates[$0] } }
                let path = try await map(roads, log: log)
                    .shortestPath(from: 0, to: 19, weight: { $0.minutes }, heuristic: heuristic, maxConcurrentLoads: limit)
                let total = path?.edges.reduce(0) { $0 + $1.minutes }
                #expect(total == left[0])
                if let path {
                    #expect(path.vertices.first == 0 && path.vertices.last == 19)
                    #expect(path.edges.map(\.source) == Array(path.vertices.dropLast()))
                    #expect(path.edges.map(\.destination) == Array(path.vertices.dropFirst()))
                    #expect(Set(path.edges).isSubset(of: roads))
                }
                let loaded = await log.loaded
                #expect(Set(loaded).count == loaded.count, "A place was loaded twice")
                #expect(await log.mostLoading <= limit)
            }
        }

        @Test func aLongerRouteCanBeCheaper() async throws {
            let roads = [road(0, 3, 9), road(0, 1, 2), road(1, 2, 2), road(2, 3, 2)]
            #expect(try await map(roads).shortestPath(from: 0, to: 3, weight: { $0.minutes })?.vertices == [0, 1, 2, 3])
            #expect(try await map(roads).shortestPath(from: 0, to: 3)?.vertices == [0, 3])
        }

        @Test func placesBeyondTheDestinationAreNotLoaded() async throws {
            // Place 4 is further away than the destination, so its roads cannot matter.
            let roads = [road(0, 1, 1), road(0, 3, 5), road(0, 4, 7), road(1, 2, 1), road(2, 3, 1), road(4, 3, 0)]
            for limit in [1, 8] {
                let log = Log()
                let path = try await map(roads, log: log).shortestPath(from: 0, to: 3, weight: { $0.minutes }, maxConcurrentLoads: limit)
                #expect(path?.vertices == [0, 1, 2, 3])
                #expect(await log.loaded == [0, 1, 2])
            }
        }

        @Test func aHeuristicLoadsLess() async throws {
            let line = { @Sendable (log: Log) in
                AsyncIncidenceGraph(edges: { (place: Int) in
                    await log.start(place)
                    await log.finish()
                    return [-1, 1].map { Road(source: place, destination: place + $0, minutes: 1) }
                })
            }
            let plain = Log()
            let guided = Log()
            let first = try await line(plain).shortestPath(from: 0, to: 10, weight: { $0.minutes }, maxConcurrentLoads: 1)
            let second = try await line(guided)
                .shortestPath(from: 0, to: 10, weight: { $0.minutes }, heuristic: { ($0 - 10).magnitude }, maxConcurrentLoads: 1)
            #expect(first?.vertices == Array(0 ... 10))
            #expect(second?.vertices == Array(0 ... 10))
            #expect(await plain.loaded.count >= 19)
            #expect(await guided.loaded == Array(0 ..< 10))
        }

        /// Every place but the first waits until three are loading, so the search only ends if loads overlap.
        @Test func placesLoadAtTheSameTime() async throws {
            let log = Log()
            let map = AsyncIncidenceGraph(edges: { (place: Int) in
                await log.start(place)
                while place > 0, await log.loaded.count < 4 { await Task.yield() }
                await log.finish()
                return place == 0 ? (1 ... 3).map { Road(source: 0, destination: $0, minutes: UInt($0)) } : []
            })
            #expect(try await map.shortestPath(from: 0, to: 9, weight: { $0.minutes }, maxConcurrentLoads: 3) == nil)
            #expect(await log.mostLoading == 3)
        }

        @Test func aPathCanBeOutOfReachOrTooExpensive() async throws {
            let roads = [road(0, 1, 2), road(1, 2, 3)]
            #expect(try await map(roads).shortestPath(from: 2, to: 0, weight: { $0.minutes }) == nil)
            #expect(try await map(roads).shortestPath(from: 0, to: 2, weight: { $0.minutes }, maximumCost: 4) == nil)
            #expect(try await map(roads).shortestPath(from: 0, to: 2, weight: { $0.minutes }, maximumCost: 5)?.vertices == [0, 1, 2])

            let endless = AsyncIncidenceGraph(edges: { (place: Int) in [Road(source: place, destination: place + 1, minutes: 1)] })
            #expect(try await endless.shortestPath(from: 0, to: -1, weight: { $0.minutes }, maximumCost: 30) == nil)
        }

        @Test func theSourceCanBeTheDestination() async throws {
            let log = Log()
            let path = try await map([road(0, 0, 1)], log: log).shortestPath(from: 0, to: 0, weight: { $0.minutes })
            #expect(path?.vertices == [0])
            #expect(path?.edges.isEmpty == true)
            #expect(await log.loaded.isEmpty)
        }

        @Test func theCheapestMatchWins() async throws {
            let roads = [road(0, 10, 9), road(0, 1, 2), road(1, 20, 3)]
            let path = try await map(roads).shortestPath(from: 0, until: { $0 >= 10 }, weight: { $0.minutes })
            #expect(path?.vertices == [0, 1, 20])
        }

        @Test func signedWeightsAreChecked() async throws {
            let roads = [road(0, 2, 9), road(0, 1, 2), road(1, 2, 3)]
            let path = try await map(roads).shortestPath(from: 0, to: 2, weight: { Nonnegative(Double($0.minutes) / 2) }, maximumCost: 2.5)
            #expect(path?.vertices == [0, 1, 2])
        }

        @Test func aTotalThatDoesNotFitIsOutOfReach() async throws {
            let roads = [road(0, 1, .max), road(1, 2, 2), road(0, 3, 1)]
            #expect(try await map(roads).shortestPath(from: 0, to: 2, weight: { $0.minutes }) == nil)
            #expect(try await map(roads).shortestPath(from: 0, to: 1, weight: { $0.minutes }, heuristic: { _ in 5 })?.vertices == [0, 1])
        }

        @Test func onlyAFailureOnTheWayMatters() async throws {
            let map = AsyncIncidenceGraph(edges: { (place: Int) in
                if place == 2 { throw Closed() }
                // Hold the search back until the load of place 2, started ahead, has failed.
                if place == 1 { for _ in 0 ..< 50 { await Task.yield() } }
                return [
                    Road(source: 0, destination: 1, minutes: 1), Road(source: 0, destination: 2, minutes: 5),
                    Road(source: 1, destination: 3, minutes: 1), Road(source: 1, destination: 4, minutes: 9),
                ]
                .filter { $0.source == place }
            })
            #expect(try await map.shortestPath(from: 0, to: 3, weight: { $0.minutes })?.vertices == [0, 1, 3])
            do {
                _ = try await map.shortestPath(from: 0, to: 4, weight: { $0.minutes })
                Issue.record("The failure was not reported")
            } catch is Closed {}
        }

        @Test func cancellingTheCallerEndsTheSearch() async throws {
            let log = Log()
            let map = AsyncIncidenceGraph(edges: { (place: Int) in
                await log.start(place)
                while place > 0, !Task.isCancelled { await Task.yield() }
                await log.finish(cancelled: Task.isCancelled)
                return (1 ... 3).map { Road(source: place, destination: place + $0, minutes: 1) }
            })
            let trip = Task { try await map.shortestPath(from: 0, to: 100, weight: { $0.minutes }, maxConcurrentLoads: 3) }
            while await log.loading < 3 { await Task.yield() }
            trip.cancel()
            do {
                _ = try await trip.value
                Issue.record("The search was not cancelled")
            } catch is CancellationError {}
            #expect(await log.loading == 0)
            #expect(await log.cancelled == 3)
            #expect(await log.loaded.count == 4)
        }

        @MainActor @Test func theMainActorCanAsk() async throws {
            let roads = [road(0, 1, 2), road(1, 2, 3)]
            let path = try await map(roads).shortestPath(from: 0, to: 2, weight: { $0.minutes }, heuristic: { _ in 0 })
            #expect(path?.vertices == [0, 1, 2])
        }
    }
#endif
