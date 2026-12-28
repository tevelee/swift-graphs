#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import Testing
    @testable import Graphs

    struct HamiltonianRemainingVerticesTests {
        typealias Network = InlineGraph<Int, SimpleEdge<Int>>

        /// A few edges per vertex, so some searches succeed late and others not at all.
        static func network(vertexCount: Int, edgeCount: Int, seed: UInt64) -> Network {
            var state = seed
            func next() -> Int {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return Int(state >> 33) % vertexCount
            }
            return Network(vertices: 0 ..< vertexCount, edges: (0 ..< edgeCount).map { _ in SimpleEdge(source: next(), destination: next()) })
        }

        static func grid(width: Int, height: Int) -> Network {
            let right = (0 ..< width * height).filter { $0 % width + 1 < width }.map { ($0, $0 + 1) }
            let down = (0 ..< width * (height - 1)).map { ($0, $0 + width) }
            return Network(
                vertices: 0 ..< width * height,
                edges: (right + down).flatMap { [SimpleEdge(source: $0, destination: $1), SimpleEdge(source: $1, destination: $0)] }
            )
        }

        /// The first complete route in the order of the edges, without any shortcut.
        static func firstRoute(in graph: Network, after path: [Int], goal: HamiltonianGoal<Int>) -> [Int]? {
            let last = path[path.count - 1]
            let destinations = graph.successors(of: last)
            if path.count == graph.vertexCount {
                switch goal {
                    case .path: return path
                    case .pathEnding(let target): return last == target ? path : nil
                    case .cycle: return destinations.contains(path[0]) ? path + [path[0]] : nil
                }
            }
            for next in destinations where !path.contains(next) {
                if let route = firstRoute(in: graph, after: path + [next], goal: goal) { return route }
            }
            return nil
        }

        /// Walks through every path of a graph. The counts must match a fresh start at each step, also on the way back,
        /// and a path that can be completed is never given up.
        @Test(arguments: UInt64(1) ... 40)
        func onlyHopelessPathsAreGivenUp(seed: UInt64) {
            let graph = Self.network(vertexCount: 5, edgeCount: 6 + Int(seed % 7), seed: seed)
            let listing = Array(graph.vertices())
            var givenUp = 0
            for goal in [HamiltonianGoal<Int>.path, .pathEnding(at: 3), .cycle] {
                func start() -> RemainingVertices<Int> {
                    RemainingVertices(listing, goal: goal, cancellation: GraphCancellation(Network.self)) { Array(graph.successors(of: $0)) }
                }
                func expectSame(_ counted: RemainingVertices<Int>, after path: [Int]) {
                    var fresh = start()
                    for vertex in path { fresh.visit(vertex) }
                    #expect(counted.remains == fresh.remains && counted.waysIn == fresh.waysIn && counted.waysOut == fresh.waysOut, "\(path)")
                    let waiting = listing.filter { fresh.remains[$0] }
                    #expect(counted.withoutWayIn == waiting.filter { fresh.waysIn[$0] == 0 }.count, "\(path)")
                    #expect(counted.withoutWayOut == waiting.filter { fresh.waysOut[$0] == 0 && $0 != fresh.end }.count, "\(path)")
                }
                var counted = start()
                func walk(_ path: [Int]) {
                    counted.visit(path[path.count - 1])
                    expectSame(counted, after: path)
                    if path.count < listing.count {
                        if counted.areOutOfReach {
                            givenUp += 1
                            #expect(Self.firstRoute(in: graph, after: path, goal: goal) == nil, "\(path)")
                        }
                        for next in graph.successors(of: path[path.count - 1]) where !path.contains(next) { walk(path + [next]) }
                    }
                    counted.removeLast()
                    expectSame(counted, after: path.dropLast())
                }
                for vertex in listing { walk([vertex]) }
            }
            #expect(givenUp > 0)
        }

        /// These graphs need enough steps that the search starts to count.
        @Test(arguments: UInt64(1) ... 60)
        func longSearchesReturnTheFirstRouteInEdgeOrder(seed: UInt64) {
            let graph = Self.network(vertexCount: 9, edgeCount: 20 + Int(seed % 8), seed: seed)
            func first(_ goal: HamiltonianGoal<Int>, from starts: [Int]) -> [Int]? {
                starts.lazy.compactMap { Self.firstRoute(in: graph, after: [$0], goal: goal) }.first
            }
            let all = Array(graph.vertices())
            #expect(graph.hamiltonian.path(using: .backtracking())?.vertices == first(.path, from: all))
            #expect(graph.hamiltonian.path(from: 2, using: .backtracking())?.vertices == first(.path, from: [2]))
            #expect(graph.hamiltonian.path(from: 2, to: 5, using: .backtracking())?.vertices == first(.pathEnding(at: 5), from: [2]))
            #expect(graph.hamiltonian.cycle(using: .backtracking())?.vertices == first(.cycle, from: all))
        }

        /// A grid with an odd number of vertices has no cycle. Trying every path of this one takes 14,253 steps.
        /// The cycle of the larger grid is only found this fast if the search keeps a way back to the start.
        @Test(arguments: [(3, 5, false), (4, 7, true)])
        func gridsAreDecidedInFewSteps(width: Int, height: Int, hasCycle: Bool) {
            var steps = 0
            let cycle = Self.grid(width: width, height: height).hamiltonian.cycle(
                using: BacktrackingHamiltonianPath().observing(BacktrackingHamiltonianPath<Network>.EventCases.vertexAddedToPath) { _ in steps += 1 }
            )
            #expect((cycle != nil) == hasCycle)
            #expect(steps < 600)
        }

        /// At most one of the outer vertices can come last, and at most one first.
        @Test func aStarWithoutAPathIsDecidedInFewSteps() {
            let leaves = 1 ..< 200
            let star = Network(vertices: 0 ..< 200, edges: leaves.flatMap { [SimpleEdge(source: 0, destination: $0), SimpleEdge(source: $0, destination: 0)] })
            var steps = 0
            let path = star.hamiltonian.path(
                using: .heuristic().observing(HeuristicHamiltonianPath<Network>.EventCases.vertexAddedToPath) { _ in steps += 1 }
            )
            #expect(path == nil)
            #expect(steps < 1000)
        }

        /// A vertex that the graph lists twice still needs only one visit.
        @Test func repeatedListingsCountOnce() {
            struct Repeating: IncidenceGraph, VertexListGraph {
                var base: Network
                func vertices() -> [Int] { Array(base.vertices()) + Array(base.vertices()) }
                func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] { Array(base.outgoingEdges(of: vertex)) }
                func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
                func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
            }
            var found = 0
            for seed in UInt64(1) ... 20 {
                let graph = Self.network(vertexCount: 9, edgeCount: 27, seed: seed)
                let path = Repeating(base: graph).hamiltonian.path(using: .backtracking())
                #expect(path?.vertices == graph.hamiltonian.path(using: .backtracking())?.vertices)
                if path != nil { found += 1 }
            }
            #expect(found > 0)
        }
    }
#endif
