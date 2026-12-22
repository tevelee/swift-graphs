#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    @testable import Graphs
    import Testing

    struct IndependentSetTests {
        private struct Booking: Hashable {
            var name: String
            var hours: Range<Int>
            var price: Int
        }

        private func conflicts(_ bookings: [Booking]) -> InlineGraph<Booking, SimpleEdge<Booking>> {
            let pairs = bookings.indices.flatMap { a in bookings[(a + 1)...].map { (bookings[a], $0) } }
            return InlineGraph(vertices: bookings, edges: pairs.filter { $0.hours.overlaps($1.hours) })
        }

        @Test func bookingsThatDoNotOverlapAreChosen() {
            let bookings = [
                Booking(name: "Wedding", hours: 9 ..< 18, price: 900), Booking(name: "Yoga", hours: 8 ..< 10, price: 60),
                Booking(name: "Choir", hours: 10 ..< 12, price: 80), Booking(name: "Chess", hours: 13 ..< 17, price: 70),
            ]
            let most = conflicts(bookings).maximumIndependentSet()
            #expect(most.vertices.map(\.name) == ["Yoga", "Choir", "Chess"])
            #expect(most.value == 3)
            #expect(most.isOptimal)
            let best = conflicts(bookings).maximumIndependentSet(value: \.price)
            #expect(best.vertices.map(\.name) == ["Wedding"])
            #expect(best.value == 900)
            #expect(best.vertexCover.map(\.name) == ["Yoga", "Choir", "Chess"])
        }

        @Test func emptyGraphsAndLoopsWork() {
            let empty = InlineGraph<Int, SimpleEdge<Int>>(edges: []).maximumIndependentSet()
            #expect(empty.vertices.isEmpty && empty.isOptimal && empty.value == 0)
            // A vertex with a loop is in conflict with itself.
            let loop = InlineGraph(edges: [(1, 1), (2, 3), (3, 2), (2, 3)]).maximumIndependentSet()
            #expect(loop.vertices.count == 1)
            #expect(loop.vertexCover.contains(1))
        }

        @Test func worthlessVerticesAreLeftOut() {
            let graph = InlineGraph(vertices: [1, 2, 3, 4], edges: [(1, 2)])
            let result = graph.maximumIndependentSet { [1: 2.5, 2: 1, 3: 0, 4: -1][$0] ?? .nan }
            #expect(result.vertices == [1])
            #expect(result.vertexCover == [2, 3, 4])
            #expect(result.value == 2.5)
        }

        private func neighbors(_ edges: [(Int, Int)], count: Int) -> [Set<Int>] {
            var neighbors = [Set<Int>](repeating: [], count: count)
            for (a, b) in edges {
                neighbors[a].insert(b)
                neighbors[b].insert(a)
            }
            return neighbors
        }

        @Test func resultsMatchTryingEverySubset() {
            for round in 0 ..< 300 {
                let count = 1 + round % 13
                let edges = (0 ..< Int.random(in: 0 ... count * 3)).map { _ in (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count)) }
                let values = (0 ..< count).map { _ in UInt.random(in: 1 ... (round.isMultiple(of: 2) ? 1 : 20)) }
                let near = neighbors(edges, count: count)
                var best: UInt = 0
                for choice in 0 ..< 1 << count {
                    let members = (0 ..< count).filter { choice & 1 << $0 != 0 }
                    let total = members.reduce(0) { $0 + values[$1] }
                    if total > best, members.allSatisfy({ near[$0].isDisjoint(with: members) }) { best = total }
                }
                let graph = InlineGraph(vertices: Array(0 ..< count), edges: edges)
                let result = graph.maximumIndependentSet { values[$0] }
                #expect(result.value == best, "\(edges) \(values)")
                #expect(result.value == result.vertices.reduce(0) { $0 + values[$1] })
                #expect(result.vertices.allSatisfy { near[$0].isDisjoint(with: result.vertices) })
                #expect(Set(result.vertices).union(result.vertexCover).count == count)
                #expect(result.vertices.count + result.vertexCover.count == count)
                #expect(result.isOptimal)
            }
        }

        /// Without cliques larger than an edge, the best set follows from a maximum matching (Kőnig's theorem).
        @Test func largeTwoSidedGraphsAreSolvedExactly() {
            let count = 400
            let edges = (0 ..< 900).map { _ in (Int.random(in: 0 ..< count), Int.random(in: count ..< 2 * count)) }
            let graph = InlineGraph(vertices: Array(0 ..< 2 * count), edges: edges)
            var partner = [Int?](repeating: nil, count: 2 * count)
            let near = neighbors(edges, count: 2 * count)
            func matches(_ vertex: Int, _ seen: inout Set<Int>) -> Bool {
                for other in near[vertex] where seen.insert(other).inserted {
                    if let current = partner[other], !matches(current, &seen) { continue }
                    partner[other] = vertex
                    return true
                }
                return false
            }
            let matched = (0 ..< count).filter { vertex in
                var seen: Set<Int> = []
                return matches(vertex, &seen)
            }
            let result = graph.maximumIndependentSet()
            #expect(result.vertices.allSatisfy { near[$0].isDisjoint(with: result.vertices) })
            #expect(result.value <= 2 * count - matched.count)
            // The search has a limit, so a hard case can end without proof. It must still be close.
            #expect(result.value >= (2 * count - matched.count) * 98 / 100)
            #expect(!result.isOptimal || result.value == 2 * count - matched.count)
        }

        /// With limits this low, the search cannot prove anything.
        @Test(arguments: [80, 600]) func hardGraphsGiveAValidSetWithoutProof(count: Int) {
            let edges = (0 ..< count * 8).map { _ in (Int.random(in: 0 ..< count), Int.random(in: 0 ..< count)) }.filter { $0.0 != $0.1 }
            let near = neighbors(edges, count: count)
            func solve() -> (chosen: [Int], isOptimal: Bool) {
                var solver = IndependentSetSolver(
                    rows: near.map { $0.sorted() },
                    values: (0 ..< count).map { 1 + $0 % 3 },
                    isExcluded: Array(repeating: false, count: count)
                )
                solver.limits = (proof: 100, attempts: 100, neighbors: 100_000)
                solver.solve(GraphCancellation(InlineGraph<Int, SimpleEdge<Int>>.self))
                return ((0 ..< count).filter { solver.isChosen[$0] }, solver.isOptimal)
            }
            let result = solve()
            #expect(!result.isOptimal)
            #expect(result.chosen.allSatisfy { near[$0].isDisjoint(with: result.chosen) })
            // Nobody else can join the set.
            #expect(Set(0 ..< count).subtracting(result.chosen).allSatisfy { !near[$0].isDisjoint(with: result.chosen) })
            // The same graph always gives the same answer.
            #expect(solve().chosen == result.chosen)
        }

        @Test func aCancelledTaskGetsNoSet() async {
            let graph = InlineGraph(edges: [(1, 2), (2, 3)])
            let isCancelled = await Task { () -> Bool in
                withUnsafeCurrentTask { $0?.cancel() }
                return (try? graph.withTaskCancellation { $0.maximumIndependentSet().value }) == nil
            }.value
            #expect(isCancelled)
        }
    }
#endif
