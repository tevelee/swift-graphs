#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    /// A mutable, integer-indexed combinatorial embedding (rotation system) supporting the
    /// half-edge operations needed by the Chrobak-Payne straight-line drawing algorithm.
    ///
    /// This mirrors the `cw` / `ccw` / `first_nbr` half-edge data structure of NetworkX's
    /// `PlanarEmbedding`, restricted to `Int` vertex indices.
    final class MutablePlanarRotation {
        let n: Int

        private struct Links {
            var cw: Int
            var ccw: Int
            var visited = false
        }

        private var links: [[Int: Links]]
        private var firstNbr: [Int]

        /// Builds a mutable embedding from a clockwise rotation system over indices `0..<n`.
        init(rotation: [[Int]]) {
            n = rotation.count
            links = Array(repeating: [:], count: n)
            firstNbr = Array(repeating: -1, count: n)
            for v in 0 ..< n {
                let order = rotation[v]
                let degree = order.count
                guard degree > 0 else { continue }
                links[v].reserveCapacity(degree)
                firstNbr[v] = order[0]
                for i in 0 ..< degree {
                    links[v][order[i]] = Links(cw: order[(i + 1) % degree], ccw: order[(i + degree - 1) % degree])
                }
            }
        }

        func hasEdge(_ v: Int, _ w: Int) -> Bool { links[v][w] != nil }

        func ccw(_ v: Int, _ w: Int) -> Int { links[v][w]!.ccw }

        /// The two directions may border different faces. Keep the mark on the half-edge
        /// so inserting a diagonal preserves the marks of its neighbors.
        @discardableResult
        func visit(_ v: Int, _ w: Int) -> Bool {
            guard !links[v][w]!.visited else { return false }
            links[v][w]!.visited = true
            return true
        }

        /// The clockwise-ordered neighbors of `v`.
        func neighborsCW(_ v: Int) -> [Int] {
            guard firstNbr[v] != -1 else { return [] }
            var result: [Int] = []
            result.reserveCapacity(links[v].count)
            let start = firstNbr[v]
            var current = start
            repeat {
                result.append(current)
                current = links[v][current]!.cw
            } while current != start
            return result
        }

        /// The next half-edge along the face to the left of `(v -> w)`.
        func nextFaceHalfEdge(_ v: Int, _ w: Int) -> (Int, Int) {
            (w, ccw(w, v))
        }

        /// Inserts the half-edge `start -> end` clockwise next to `start -> reference`.
        func addHalfEdgeCW(_ start: Int, _ end: Int, _ reference: Int?) {
            guard let r = reference else {
                links[start][end] = Links(cw: end, ccw: end)
                firstNbr[start] = end
                return
            }
            let next = links[start][r]!.cw
            links[start][r]!.cw = end
            links[start][next]!.ccw = end
            links[start][end] = Links(cw: next, ccw: r)
        }

        /// Inserts the half-edge `start -> end` counter-clockwise next to `start -> reference`.
        func addHalfEdgeCCW(_ start: Int, _ end: Int, _ reference: Int?) {
            guard let r = reference else {
                addHalfEdgeCW(start, end, nil)
                return
            }
            addHalfEdgeCW(start, end, ccw(start, r))
            if r == firstNbr[start] { firstNbr[start] = end }
        }

        /// Inserts `end` as the first (leftmost) neighbor of `start`.
        func addHalfEdgeFirst(_ start: Int, _ end: Int) {
            addHalfEdgeCCW(start, end, firstNbr[start] != -1 ? firstNbr[start] : nil)
        }

        /// Connects two components by adding an edge between `v` and `w`.
        func connectComponents(_ v: Int, _ w: Int) {
            addHalfEdgeFirst(v, w)
            addHalfEdgeFirst(w, v)
        }
    }

    /// Chrobak-Payne (de Fraysseix-Pach-Pollack) straight-line grid drawing, ported from
    /// NetworkX's `combinatorial_embedding_to_pos`.
    @usableFromInline
    enum PlanarDrawingCore {
        /// Computes integer grid coordinates for a planar rotation system over indices `0..<n`.
        /// Returns one `(x, y)` per index. The edges of the embedding draw as straight,
        /// non-crossing segments.
        @usableFromInline
        static func positions(rotation: [[Int]]) -> [(x: Int, y: Int)] {
            let n = rotation.count
            if n < 4 {
                let defaults: [(Int, Int)] = [(0, 0), (2, 0), (1, 1)]
                return (0 ..< n).map { defaults[$0] }
            }

            let embedding = MutablePlanarRotation(rotation: rotation)
            let outerFace = triangulate(embedding)
            let ordering = canonicalOrdering(embedding, outerFace: outerFace)

            // Vertices are dense rotation indices. Store horizontal offsets in
            // the output until the tree walk converts them to absolute positions.
            var positions = Array(repeating: (x: 0, y: 0), count: n)
            var leftChild = [Int?](repeating: nil, count: n)
            var rightChild = [Int?](repeating: nil, count: n)

            let v1 = ordering[0].vertex
            let v2 = ordering[1].vertex
            let v3 = ordering[2].vertex
            rightChild[v1] = v3
            rightChild[v3] = v2
            positions[v2] = (1, 0)
            positions[v3] = (1, 1)

            for k in 3 ..< ordering.count {
                let vk = ordering[k].vertex
                let contour = ordering[k].outerFace
                let wp = contour[0]
                let wp1 = contour[1]
                let wq = contour[contour.count - 1]
                let wq1 = contour[contour.count - 2]
                let addsMultiTriangle = contour.count > 2

                positions[wp1].x += 1
                positions[wq].x += 1

                let span = contour[1...].reduce(0) { $0 + positions[$1].x }
                let offset = (-positions[wp].y + span + positions[wq].y) / 2
                positions[vk] = (offset, (positions[wp].y + span + positions[wq].y) / 2)
                positions[wq].x = span - offset

                rightChild[wp] = vk
                rightChild[vk] = wq
                if addsMultiTriangle {
                    positions[wp1].x -= offset
                    leftChild[vk] = wp1
                    rightChild[wq1] = nil
                }
            }

            var remaining = [v1]
            while let parent = remaining.popLast() {
                let x = positions[parent].x
                if let left = leftChild[parent] {
                    positions[left].x += x
                    remaining.append(left)
                }
                if let right = rightChild[parent] {
                    positions[right].x += x
                    remaining.append(right)
                }
            }
            return positions
        }

        // MARK: - Triangulation

        /// Triangulates the embedding in place and returns the three outer-face vertices.
        private static func triangulate(_ embedding: MutablePlanarRotation) -> [Int] {
            let componentReps = connectedComponentRepresentatives(embedding)
            for i in 0 ..< (componentReps.count - 1) {
                embedding.connectComponents(componentReps[i], componentReps[i + 1])
            }

            // A starting half-edge is enough to walk each face again. Keep the
            // first longest face for the outside and triangulate it last.
            var faces: [(Int, Int)] = []
            var outer = 0
            var longest = 0
            var lastFace = Array(repeating: -1, count: embedding.n)
            for v in 0 ..< embedding.n {
                for w in embedding.neighborsCW(v) {
                    guard embedding.visit(v, w) else { continue }
                    let size = makeBiconnected(embedding, v, w, face: faces.count, lastFace: &lastFace)
                    if size > longest {
                        longest = size
                        outer = faces.count
                    }
                    faces.append((v, w))
                }
            }

            for index in faces.indices where index != outer {
                triangulateFace(embedding, faces[index].0, faces[index].1)
            }
            let (a, b) = faces[outer]
            triangulateFace(embedding, a, b)
            return [a, b, embedding.ccw(b, a)]
        }

        private static func triangulateFace(_ embedding: MutablePlanarRotation, _ start1: Int, _ start2: Int) {
            var v1 = start1
            var v2 = start2
            var (_, v3) = embedding.nextFaceHalfEdge(v1, v2)
            var (_, v4) = embedding.nextFaceHalfEdge(v2, v3)
            if v1 == v2 || v1 == v3 { return }
            while v1 != v4 {
                if embedding.hasEdge(v1, v3) {
                    // Edge already exists — can't triangulate here; advance along the face.
                    v1 = v2
                    v2 = v3
                    v3 = v4
                } else {
                    // Add diagonal v1-v3 to triangulate this face.
                    embedding.addHalfEdgeCW(v1, v3, v2)
                    embedding.addHalfEdgeCCW(v3, v1, v2)
                    v2 = v3
                    v3 = v4
                }
                (_, v4) = embedding.nextFaceHalfEdge(v2, v3)
            }
        }

        private static func makeBiconnected(
            _ embedding: MutablePlanarRotation,
            _ startingNode: Int,
            _ outgoingNode: Int,
            face: Int,
            lastFace: inout [Int]
        ) -> Int {
            var v1 = startingNode
            var v2 = outgoingNode
            var size = 1
            lastFace[startingNode] = face
            var (_, v3) = embedding.nextFaceHalfEdge(v1, v2)

            while v2 != startingNode || v3 != outgoingNode {
                if v1 == v2 { break }  // invalid half-edge guard
                if lastFace[v2] == face {
                    embedding.addHalfEdgeCW(v1, v3, v2)
                    embedding.addHalfEdgeCCW(v3, v1, v2)
                    embedding.visit(v2, v3)
                    embedding.visit(v3, v1)
                    v2 = v1
                } else {
                    lastFace[v2] = face
                    size += 1
                }
                v1 = v2
                let next = embedding.nextFaceHalfEdge(v2, v3)
                v2 = v3
                v3 = next.1
                embedding.visit(v1, v2)
            }
            return size
        }

        // MARK: - Canonical ordering

        private struct OrderingEntry {
            var vertex: Int
            var outerFace: [Int]
        }

        private static func canonicalOrdering(_ embedding: MutablePlanarRotation, outerFace: [Int]) -> [OrderingEntry] {
            let n = embedding.n
            let v1 = outerFace[0]
            let v2 = outerFace[1]
            var chords = Array(repeating: 0, count: n)
            var marked = Array(repeating: false, count: n)
            var exposedBy = Array(repeating: -1, count: n)
            // Break ties in reverse face traversal order, independent of hash seeds.
            var candidates = outerFace

            var ccwNbr = [Int?](repeating: nil, count: n)
            var cwNbr = [Int?](repeating: nil, count: n)

            var prev = v2
            for idx in 2 ..< outerFace.count {
                ccwNbr[prev] = outerFace[idx]
                prev = outerFace[idx]
            }
            ccwNbr[prev] = v1

            prev = v1
            for idx in stride(from: outerFace.count - 1, through: 1, by: -1) {
                cwNbr[prev] = outerFace[idx]
                prev = outerFace[idx]
            }

            func isOuterFaceNbr(_ x: Int, _ y: Int) -> Bool {
                ccwNbr[x] == y || cwNbr[x] == y
            }
            func isOnOuterFace(_ x: Int) -> Bool {
                !marked[x] && (ccwNbr[x] != nil || x == v1)
            }

            for v in outerFace {
                for nbr in embedding.neighborsCW(v) where isOnOuterFace(nbr) && !isOuterFaceNbr(v, nbr) {
                    chords[v] += 1
                }
            }

            var ordering = [OrderingEntry](repeating: OrderingEntry(vertex: -1, outerFace: []), count: n)
            ordering[0] = OrderingEntry(vertex: v1, outerFace: [])
            ordering[1] = OrderingEntry(vertex: v2, outerFace: [])

            for k in stride(from: n - 1, through: 2, by: -1) {
                // A new chord can invalidate a candidate. Skip stale entries on
                // removal so each insertion still costs amortized constant time.
                var v = candidates.removeLast()
                while v == v1 || v == v2 || marked[v] || chords[v] != 0 {
                    v = candidates.removeLast()
                }
                marked[v] = true

                var wp = -1
                var wq = -1
                for nbr in embedding.neighborsCW(v) {
                    if marked[nbr] { continue }
                    if isOnOuterFace(nbr) {
                        if nbr == v1 {
                            wp = v1
                        } else if nbr == v2 {
                            wq = v2
                        } else if cwNbr[nbr] == v {
                            wp = nbr
                        } else {
                            wq = nbr
                        }
                    }
                    if wp != -1 && wq != -1 { break }
                }

                var wpWq = [wp]
                var nbr = wp
                while nbr != wq {
                    let nextNbr = embedding.ccw(v, nbr)
                    wpWq.append(nextNbr)
                    cwNbr[nbr] = nextNbr
                    ccwNbr[nextNbr] = nbr
                    nbr = nextNbr
                }
                // DO NOT add cwNbr[wp]=wq here — the walk loop already set the chain correctly.

                if wpWq.count == 2 {
                    // wp and wq were connected by a chord through v; removing v resolves it.
                    for w in [wp, wq] {
                        chords[w] -= 1
                        candidates.append(w)
                    }
                } else {
                    let interior = wpWq.dropFirst().dropLast()
                    // Both endpoints of a chord exposed together count it in their own scans.
                    for w in interior { exposedBy[w] = v }
                    for w in interior {
                        candidates.append(w)
                        for candidate in embedding.neighborsCW(w) where isOnOuterFace(candidate) && !isOuterFaceNbr(w, candidate) {
                            chords[w] += 1
                            if exposedBy[candidate] != v {
                                chords[candidate] += 1
                            }
                        }
                    }
                }

                ordering[k] = OrderingEntry(vertex: v, outerFace: wpWq)
            }

            return ordering
        }

        // MARK: - Connectivity

        private static func connectedComponentRepresentatives(_ embedding: MutablePlanarRotation) -> [Int] {
            var seen = Array(repeating: false, count: embedding.n)
            var reps: [Int] = []
            for start in 0 ..< embedding.n where !seen[start] {
                reps.append(start)
                var stack = [start]
                seen[start] = true
                while let v = stack.popLast() {
                    for w in embedding.neighborsCW(v) where !seen[w] {
                        seen[w] = true
                        stack.append(w)
                    }
                }
            }
            return reps
        }
    }
#endif
