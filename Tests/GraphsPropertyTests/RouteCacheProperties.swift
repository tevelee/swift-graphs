import GraphChecks
import Graphs
import PropertyBased
import Testing

/// Exercises the two-level route map from Reusing Results. Replaying a query
/// can cost a new search, just a reconstruction, or neither.
@Suite(.replaySeed)
struct RouteCacheProperties {
    private enum Request: Sendable {
        case read(Int, Int)
        case discardPath(Int, Int)
        case discardOrigin(Int)
        case discardAll
    }

    @Test func routeQueriesReuseOnlyRetainedWork() async {
        let requests = zip(Gen.int(in: 0 ... 11), GraphGen.vertex, GraphGen.vertex).array(of: 1 ... 40)
        await propertyCheck(count: iterations, input: GraphGen.graph(weights: 1 ... 1), requests) { spec, raw in
            let steps: [Request] = raw.map { operation, a, b in
                let source = a % spec.vertexCount
                let target = b % spec.vertexCount
                switch operation {
                    case 0: return .discardAll
                    case 1: return .discardOrigin(source)
                    case 2: return .discardPath(source, target)
                    default: return .read(source, target)
                }
            }
            let limits: [(Int?, Int?)] = [(nil, 2), (2, nil), (1, 0), (0, 1), (2, 2)]
            for (origins, paths) in limits {
                check(spec, steps, origins: origins, paths: paths)
            }
        }
    }

    // Looking up a path map to invalidate a destination also touches its origin.
    // Origin 2 is refreshed before 1 arrives, so 0 must be rebuilt on the last access.
    @Test func invalidationRespectsOriginRecency() {
        let spec = GraphSpec(vertexCount: 3, arcs: [Arc(source: 0, target: 2, weight: 1)])
        check(spec, [2, 0, 2, 1, 0].map { .discardPath($0, 0) }, origins: 2, paths: nil)
    }

    @Test func invalidatingAnAbsentOriginPreservesTheOtherSearch() {
        let spec = GraphSpec(vertexCount: 2, arcs: [Arc(source: 0, target: 0, weight: 1)])
        check(spec, [.discardPath(0, 0), .discardOrigin(1), .discardPath(0, 0)], origins: 2, paths: nil)
    }

    @Test func cachedMissesAgeLikeRoutesAndDoNotRestartAnExhaustedSearch() {
        let spec = GraphSpec(vertexCount: 3, arcs: [Arc(source: 0, target: 1, weight: 1)])
        check(spec, [2, 1, 2, 0, 2, 1].map { .read(0, $0) }, origins: 1, paths: 2)
    }

    // Model LRU with timestamps, independently of the library's ordered keys.
    private struct Row {
        var lastRead: Int
        var paths: [Int: Int] = [:]
        var settled: Set<Int> = []

        mutating func validate(
            _ path: GraphPath<Built.Vertex, Built.Edge>?,
            in built: Built,
            from source: Int,
            to target: Int,
            examined: [Int],
            context: Comment
        ) {
            let hops = built.spec.hops(from: source)
            do {
                try built.spec.validateShortestPath(path.map(built.route), from: source, to: target, optimum: hops[target].map(Double.init))
            } catch {
                Issue.record("\(context.rawValue), \(error)")
            }

            // Allow any tie order. A miss stops at the requested vertex or
            // exhausts the reachable component. Each vertex settles only once.
            if settled.contains(target) {
                #expect(examined.isEmpty, context)
            } else if hops[target] != nil {
                #expect(examined.last == target, context)
            }
            let bound = hops[target] ?? Int.max
            for vertex in examined {
                #expect(settled.insert(vertex).inserted, context)
                #expect(hops[vertex].map { $0 <= bound } == true, context)
            }
            for vertex in built.spec.vertices where (hops[vertex] ?? Int.max) < bound {
                #expect(settled.contains(vertex), context)
            }
        }
    }

    private func check(_ spec: GraphSpec, _ steps: [Request], origins: Int?, paths: Int?) {
        let built = Built(spec)
        var starts = 0
        var reads = 0
        var examined: [Int] = []
        let trips = built.graph.vertexMap { source in
            starts += 1
            return built.graph.search(from: source, using: .bfs().observing(.vertexExamined) { examined.append(built.id($0)) })
                .settledPaths().paths().observingReads { _, _ in reads += 1 }.memoized(capacity: paths)
        }.memoized(capacity: origins)

        let limits = "origins \(origins.map(String.init) ?? "unbounded"), paths \(paths.map(String.init) ?? "unbounded")"
        var rows: [Int: Row] = [:]
        for (time, request) in steps.enumerated() {
            starts = 0
            reads = 0
            examined.removeAll()
            let context = Comment(rawValue: "\(limits), step \(time) \(request), \(spec.listing), seed \(Replay.currentSeed ?? "unknown")")
            switch request {
                case .discardAll:
                    trips.invalidate()
                    rows.removeAll()
                    #expect(starts == 0 && reads == 0 && examined.isEmpty, context)
                case .discardOrigin(let source):
                    trips.invalidate(built.vertices[source])
                    rows[source] = nil
                    #expect(starts == 0 && reads == 0 && examined.isEmpty, context)
                case .read(let source, let target), .discardPath(let source, let target):
                    let cached = trips[built.vertices[source]]
                    #expect(starts == (rows[source] == nil ? 1 : 0), context)
                    var row = rows[source] ?? Row(lastRead: time)
                    row.lastRead = time
                    if case .read = request {
                        let path = cached[built.vertices[target]]
                        #expect(reads == (row.paths[target] == nil ? 1 : 0), context)
                        row.paths[target] = time
                        if let paths, row.paths.count > paths, let oldest = row.paths.min(by: { $0.value < $1.value }) {
                            row.paths[oldest.key] = nil
                        }
                        row.validate(path, in: built, from: source, to: target, examined: examined, context: context)
                    } else {
                        cached.invalidate(built.vertices[target])
                        row.paths[target] = nil
                        #expect(reads == 0 && examined.isEmpty, context)
                    }
                    rows[source] = row
                    if let origins, rows.count > origins, let oldest = rows.min(by: { $0.value.lastRead < $1.value.lastRead }) {
                        rows[oldest.key] = nil
                    }
            }
        }
    }
}
