#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// **Left-Right planarity test** (de Fraysseix-Rosenstiehl;
    /// Brandes 2009) operating on an integer-indexed undirected simple graph.
    ///
    /// This is the single source of truth for planarity correctness in the library: the
    /// public `PlanarPropertyAlgorithm` testers and the `PlanarEmbeddingAlgorithm` family
    /// all delegate to this engine. It performs two DFS passes (orientation then testing)
    /// to decide planarity, and a third (embedding) pass to produce a planar rotation
    /// system on success.
    ///
    /// The graph is given as a 0-based adjacency list `adj` where each undirected edge `{u,v}`
    /// appears once in `adj[u]` and once in `adj[v]`. Self-loops and parallel edges do not
    /// affect planarity and must be removed by the caller.
    final class LeftRightPlanarity {
        /// An oriented edge (dart) `u -> v` used as a dictionary key for per-edge state.
        struct Dart: Hashable {
            var u: Int
            var v: Int
            init(_ u: Int, _ v: Int) {
                self.u = u
                self.v = v
            }
        }

        /// An interval of return edges `[low, high]` along one side of a conflict pair.
        private struct Interval {
            var low: Dart?
            var high: Dart?
            var isEmpty: Bool { low == nil && high == nil }
        }

        /// A pair of left/right intervals constraining how return edges may be embedded.
        private struct ConflictPair {
            var left = Interval()
            var right = Interval()
            mutating func swap() {
                Swift.swap(&left, &right)
            }
        }

        private let n: Int
        private let adj: [[Int]]

        private var height: [Int]
        private var parentEdge: [Dart?]
        private var orientedAdj: [[Dart]]
        private var orderedAdj: [[Dart]] = []
        private var roots: [Int] = []

        private var lowpt: [Dart: Int] = [:]
        private var lowpt2: [Dart: Int] = [:]
        private var nestingDepth: [Dart: Int] = [:]
        private var ref: [Dart: Dart] = [:]
        private var side: [Dart: Int] = [:]
        private var lowptEdge: [Dart: Dart] = [:]
        private var stackBottom: [Dart: Int] = [:]

        private var stack: [ConflictPair] = []

        private var decided = false
        private var planarResult = false

        // Resolving sides consumes the reference chains and signs the depths once.
        private var rotation: [[Int]]?

        init(n: Int, adj: [[Int]]) {
            self.n = n
            self.adj = adj
            self.height = Array(repeating: -1, count: n)
            self.parentEdge = Array(repeating: nil, count: n)
            self.orientedAdj = Array(repeating: [], count: n)
        }

        /// Decides whether the graph is planar (orientation + testing). Cached.
        func isPlanar() -> Bool {
            if decided { return planarResult }
            decided = true

            if n >= 3 {
                var edgeCount = 0
                for list in adj { edgeCount += list.count }
                edgeCount /= 2
                if edgeCount > 3 * n - 6 {
                    planarResult = false
                    return false
                }
            }

            // Phase 1 - orientation. Each phase keeps its path in an array and, for each vertex, the position of the
            // next edge to follow, so a long path does not overflow the call stack.
            var next = Array(repeating: 0, count: n)
            for v in 0 ..< n where height[v] == -1 {
                height[v] = 0
                roots.append(v)
                orient(from: v, next: &next)
            }

            // Order each vertex's outgoing darts by nesting depth.
            orderedAdj = orientedAdj.map { darts in
                darts.sorted { nestingDepth[$0]! < nestingDepth[$1]! }
            }

            // Phase 2 - testing.
            next = Array(repeating: 0, count: n)
            for root in roots {
                guard test(from: root, next: &next) else {
                    planarResult = false
                    return false
                }
            }
            planarResult = true
            return true
        }

        /// Returns a planar rotation system (clockwise neighbor order per vertex index),
        /// or `nil` if the graph is non-planar.
        func planarEmbedding() -> [[Int]]? {
            guard isPlanar() else { return nil }
            if roots.count == n { return adj }  // Every vertex is isolated.
            if let rotation { return rotation }
            let result = buildEmbedding()
            rotation = result
            return result
        }

        /// Visits everything joined to `root` depth-first, directs each edge the way it is first followed,
        /// and records how far up the search tree each one leads back.
        private func orient(from root: Int, next: inout [Int]) {
            var path = [root]
            while let v = path.last {
                guard next[v] < adj[v].count else {
                    path.removeLast()
                    // The tree edge into v now knows the low points of everything below it.
                    if let e = parentEdge[v] { recordNesting(of: e) }
                    continue
                }
                let w = adj[v][next[v]]
                next[v] += 1
                // In a simple undirected DFS, a visited neighbor is either the
                // parent, an earlier ancestor, or a finished descendant. Only
                // the edge back to an earlier ancestor still needs orientation.
                if height[w] > height[v] || parentEdge[v]?.u == w { continue }

                let vw = Dart(v, w)
                orientedAdj[v].append(vw)
                lowpt[vw] = height[v]
                lowpt2[vw] = height[v]

                if height[w] == -1 {  // tree edge
                    parentEdge[w] = vw
                    height[w] = height[v] + 1
                    path.append(w)
                } else {  // back edge
                    lowpt[vw] = height[w]
                    recordNesting(of: vw)
                }
            }
        }

        /// Sets the nesting depth of an oriented edge and passes its low points on to the tree edge above it.
        private func recordNesting(of vw: Dart) {
            let v = vw.u
            nestingDepth[vw] = 2 * lowpt[vw]!
            if lowpt2[vw]! < height[v] {  // chordal
                nestingDepth[vw]! += 1
            }

            if let e = parentEdge[v] {
                if lowpt[vw]! < lowpt[e]! {
                    lowpt2[e] = min(lowpt[e]!, lowpt2[vw]!)
                    lowpt[e] = lowpt[vw]!
                } else if lowpt[vw]! > lowpt[e]! {
                    lowpt2[e] = min(lowpt2[e]!, lowpt[vw]!)
                } else {
                    lowpt2[e] = min(lowpt2[e]!, lowpt2[vw]!)
                }
            }
        }

        /// Follows the oriented edges from `root` in nesting order. Returns `false` at the first unavoidable crossing.
        private func test(from root: Int, next: inout [Int]) -> Bool {
            var path = [root]
            while let v = path.last {
                guard next[v] < orderedAdj[v].count else {
                    path.removeLast()
                    if let e = parentEdge[v] {
                        finishSubtree(below: e)
                        if !mergeReturnEdges(of: e) { return false }
                    }
                    continue
                }
                let ei = orderedAdj[v][next[v]]
                next[v] += 1
                stackBottom[ei] = stack.count

                if ei == parentEdge[ei.v] {  // tree edge
                    path.append(ei.v)
                } else {  // back edge
                    lowptEdge[ei] = ei
                    stack.append(ConflictPair(left: Interval(), right: Interval(low: ei, high: ei)))
                    if !mergeReturnEdges(of: ei) { return false }
                }
            }
            return true
        }

        /// Drops the return edges that end at the upper end of tree edge `e`, and decides on which side `e` lies.
        private func finishSubtree(below e: Dart) {
            let u = e.u
            trimBackEdges(u)
            if lowpt[e]! < height[u] {
                let top = stack[stack.count - 1]
                let hl = top.left.high
                let hr = top.right.high
                if let hl, hr == nil || lowpt[hl]! > lowpt[hr!]! {
                    ref[e] = hl
                } else {
                    ref[e] = hr
                }
            }
        }

        /// Combines the return edges of `ei` with those of the edges tested before it at the same vertex.
        private func mergeReturnEdges(of ei: Dart) -> Bool {
            let v = ei.u
            guard lowpt[ei]! < height[v] else { return true }
            if ei == orderedAdj[v].first {
                if let e = parentEdge[v] { lowptEdge[e] = lowptEdge[ei]! }
                return true
            }
            return addConstraints(ei, parentEdge[v]!)
        }

        private func conflicting(_ interval: Interval, _ b: Dart) -> Bool {
            guard let high = interval.high else { return false }
            return lowpt[high]! > lowpt[b]!
        }

        private func addConstraints(_ ei: Dart, _ e: Dart) -> Bool {
            var pair = ConflictPair()

            // Merge the return edges of ei into pair.right.
            while true {
                var q = stack.removeLast()
                if !q.left.isEmpty { q.swap() }
                if !q.left.isEmpty { return false }  // not planar
                if lowpt[q.right.low!]! > lowpt[e]! {
                    if pair.right.isEmpty {
                        pair.right.high = q.right.high
                    } else {
                        ref[pair.right.low!] = q.right.high
                    }
                    pair.right.low = q.right.low
                } else {
                    ref[q.right.low!] = lowptEdge[e]
                }
                if stack.count == stackBottom[ei]! { break }
            }

            // Merge conflicting return edges of e_1..e_{i-1} into pair.left.
            while let top = stack.last, conflicting(top.left, ei) || conflicting(top.right, ei) {
                var q = stack.removeLast()
                if conflicting(q.right, ei) { q.swap() }
                if conflicting(q.right, ei) { return false }  // not planar
                ref[pair.right.low!] = q.right.high
                if q.right.low != nil { pair.right.low = q.right.low }
                if pair.left.isEmpty {
                    pair.left.high = q.left.high
                } else {
                    ref[pair.left.low!] = q.left.high
                }
                pair.left.low = q.left.low
            }

            if !(pair.left.isEmpty && pair.right.isEmpty) {
                stack.append(pair)
            }
            return true
        }

        private func lowest(_ pair: ConflictPair) -> Int {
            if pair.left.isEmpty { return lowpt[pair.right.low!]! }
            if pair.right.isEmpty { return lowpt[pair.left.low!]! }
            return min(lowpt[pair.left.low!]!, lowpt[pair.right.low!]!)
        }

        private func trimBackEdges(_ u: Int) {
            while let top = stack.last, lowest(top) == height[u] {
                let removed = stack.removeLast()
                if let low = removed.left.low { side[low] = -1 }
            }
            guard var pair = stack.popLast() else { return }

            // Trim the left interval.
            while let high = pair.left.high, high.v == u {
                pair.left.high = ref[high]
            }
            if pair.left.high == nil, let low = pair.left.low {
                ref[low] = pair.right.low
                side[low] = -1
                pair.left.low = nil
            }

            // Trim the right interval.
            while let high = pair.right.high, high.v == u {
                pair.right.high = ref[high]
            }
            if pair.right.high == nil, let low = pair.right.low {
                ref[low] = pair.left.low
                side[low] = -1
                pair.right.low = nil
            }

            stack.append(pair)
        }

        // MARK: - Embedding phase

        /// Resolves the absolute side (+1 / -1) of an oriented edge, memoizing the result.
        private func sign(_ startE: Dart) -> Int {
            // Iterative path-compression: walk the ref chain, then multiply back.
            var chain: [Dart] = []
            var e = startE
            while let r = ref[e] {
                chain.append(e)
                ref[e] = nil
                e = r
            }
            for dart in chain.reversed() {
                side[dart] = (side[dart] ?? 1) * (side[e] ?? 1)
                e = dart
            }
            return side[startE] ?? 1
        }

        private func buildEmbedding() -> [[Int]] {
            // Apply signs to nesting depths, then re-order each vertex's darts.
            for v in 0 ..< n {
                for ei in orientedAdj[v] {
                    nestingDepth[ei] = sign(ei) * nestingDepth[ei]!
                }
            }
            orderedAdj = orientedAdj.map { darts in
                darts.sorted { nestingDepth[$0]! < nestingDepth[$1]! }
            }

            // Seed outgoing half-edges in signed order, then splice in the reverse darts.
            let embedding = MutablePlanarRotation(rotation: orderedAdj.map { $0.map(\.v) })
            var next = Array(repeating: 0, count: n)
            var anchors = Array(repeating: (left: Int?.none, right: Int?.none), count: n)
            for root in roots {
                embed(from: root, into: embedding, next: &next, anchors: &anchors)
            }
            return (0 ..< n).map { embedding.neighborsCW($0) }
        }

        /// Adds the incoming half-edges of everything below `root`, depth-first in signed nesting order.
        private func embed(
            from root: Int,
            into embedding: MutablePlanarRotation,
            next: inout [Int],
            anchors: inout [(left: Int?, right: Int?)]
        ) {
            var path = [root]
            while let v = path.last {
                guard next[v] < orderedAdj[v].count else {
                    path.removeLast()
                    continue
                }
                let ei = orderedAdj[v][next[v]]
                next[v] += 1
                let w = ei.v
                if ei == parentEdge[w] {  // tree edge
                    embedding.addHalfEdgeFirst(w, v)
                    anchors[v] = (w, w)
                    path.append(w)
                } else {  // back edge
                    if (side[ei] ?? 1) == 1 {
                        embedding.addHalfEdgeCW(w, v, anchors[w].right)
                    } else {
                        embedding.addHalfEdgeCCW(w, v, anchors[w].left)
                        anchors[w].left = v
                    }
                }
            }
        }
    }
#endif
