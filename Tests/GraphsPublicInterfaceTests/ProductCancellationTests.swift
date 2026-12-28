#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductCancellationTests {
        private typealias Vertex = Pair<Int, Int>
        private static let start = Vertex(0, 0)
        private static let end = Vertex(1, 1)

        private static func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
            _ product: G,
            steps: Int,
            optedIn: Bool
        ) where G.VertexDescriptor == Vertex {
            let view = product.filterVertices { _ in true }.memoized()
            let paths = view.search(from: start, using: .bfs()).settledPaths()
            let distance = paths.distance(to: end)
            #expect(distance == (optedIn ? nil : steps))
            #expect(paths.hasReached(start) == !optedIn)
            #expect(view.outgoingEdges(of: start).isEmpty == optedIn)
            #expect(view.incomingEdges(of: end).isEmpty == optedIn)
            #expect(view.reversed().search(from: end, using: .bfs()).settledPaths().distance(to: start) == distance)
            let nested = view.products(with: InlineGraph(edges: [(0, 1)])).cartesian()
            let outer = nested.search(from: .init(start, 0), using: .bfs()).settledPaths()
            #expect(outer.distance(to: .init(start, 1)) == (optedIn ? nil : 1))
        }

        private static func checkProducts<L: BidirectionalGraph & VertexListGraph & EdgeListGraph, R: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
            _ left: L,
            _ right: R,
            optedIn: Bool
        ) where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
            let products = left.products(with: right)
            check(products.cartesian(), steps: 2, optedIn: optedIn)
            check(products.strong(), steps: 1, optedIn: optedIn)
            check(products.tensor(), steps: 1, optedIn: optedIn)
            check(products.lexicographic(), steps: 1, optedIn: optedIn)
        }

        @Test func eitherFactorOptsTheProductIntoCancellation() async {
            await Task {
                let factor = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges()
                let completed = try? factor.withTaskCancellation { view in
                    withUnsafeCurrentTask { $0?.cancel() }
                    Self.checkProducts(view, factor, optedIn: true)
                    Self.checkProducts(factor, view, optedIn: true)
                    Self.checkProducts(view, view, optedIn: true)
                    Self.checkProducts(factor, factor, optedIn: false)
                    return true
                }
                #expect(completed == nil)
            }.value
        }

        @Test func rootCollectionStopsWhenAProductFactorCancels() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1)])
                var reads = 0
                let count = try? graph.withTaskCancellation { view in
                    let roots = (0 ..< 20).lazy.map { _ in
                        reads += 1
                        if reads == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                        return Self.start
                    }
                    let visits = graph.products(with: view).cartesian().search(fromAnyOf: roots, using: .bfs())
                    return Array(visits).count
                }
                #expect(count == nil)
                #expect(reads == 2)
            }.value
        }
    }

    extension ProductCancellationTests {
        enum Kind: CaseIterable, Sendable {
            case cartesian, tensor, strong, lexicographic
        }

        /// Stop after the product has captured its vertices and started a row.
        private static func interrupt<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
            _ product: G,
            after prefix: Int
        ) where G.VertexDescriptor == Vertex {
            var vertices = product.vertices().makeIterator()
            var edges = product.edges().makeIterator()
            var outgoing = product.outgoingEdges(of: start).makeIterator()
            var incoming = product.incomingEdges(of: .init(2, 2)).makeIterator()
            #expect(vertices.next() != nil)
            for _ in 0 ..< prefix {
                #expect(edges.next() != nil)
                #expect(outgoing.next() != nil)
                #expect(incoming.next() != nil)
            }
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(vertices.next() == nil)
            #expect(edges.next() == nil)
            #expect(outgoing.next() == nil)
            #expect(incoming.next() == nil)
        }

        private static func interrupt<L: BidirectionalGraph & VertexListGraph & EdgeListGraph, R: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
            _ kind: Kind,
            left: L,
            right: R
        ) where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
            let products = left.products(with: right)
            switch kind {
                case .cartesian: interrupt(products.cartesian(), after: 1)
                case .tensor: interrupt(products.tensor(), after: 2)
                case .strong: interrupt(products.strong(), after: 4)
                case .lexicographic: interrupt(products.lexicographic(), after: 1)
            }
        }

        @Test(arguments: Kind.allCases, [true, false])
        func bufferedRowsStopAtCancellation(_ kind: Kind, left: Bool) async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)]).indexingIncomingEdges()
                let finished = try? graph.withTaskCancellation { view in
                    if left {
                        Self.interrupt(kind, left: view, right: graph)
                    } else {
                        Self.interrupt(kind, left: graph, right: view)
                    }
                    return true
                }
                #expect(finished == nil)
            }.value
        }
    }

    extension ProductCancellationTests {
        @Test(arguments: Kind.allCases, [true, false])
        func cancellingDuringVertexCaptureStopsTheOrdinaryFactor(_ kind: Kind, left: Bool) async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
                var reads = 0
                let ordinary = graph.filterVertices { _ in
                    reads += 1
                    if reads == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                    return true
                }
                let completed = try? graph.withTaskCancellation { view in
                    switch (kind, left) {
                        case (.cartesian, true): _ = view.products(with: ordinary).cartesian().vertices()
                        case (.cartesian, false): _ = ordinary.products(with: view).cartesian().vertices()
                        case (.tensor, true): _ = view.products(with: ordinary).tensor().vertices()
                        case (.tensor, false): _ = ordinary.products(with: view).tensor().vertices()
                        case (.strong, true): _ = view.products(with: ordinary).strong().vertices()
                        case (.strong, false): _ = ordinary.products(with: view).strong().vertices()
                        case (.lexicographic, true): _ = view.products(with: ordinary).lexicographic().vertices()
                        case (.lexicographic, false): _ = ordinary.products(with: view).lexicographic().vertices()
                    }
                    return true
                }
                #expect(completed == nil)
                #expect(reads == 2)
            }.value
        }
    }

    extension ProductCancellationTests {
        @MainActor
        @Test(arguments: Kind.allCases, [false, true])
        func interruptedProductStaysFinished(_ kind: Kind, left: Bool) async throws {
            let factor = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)]).indexingIncomingEdges()
            let view = try factor.withTaskCancellation { $0 }

            func check<S: Sequence>(_ values: S) async {
                // Stop at every boundary, including the switch to simultaneous moves.
                let count = Array(values).count
                #expect(count > 1)
                for prefix in 0 ..< count {
                    var iterator = values.makeIterator()
                    for _ in 0 ..< prefix { #expect(iterator.next() != nil) }
                    await Task { @MainActor in
                        withUnsafeCurrentTask { $0?.cancel() }
                        #expect(iterator.next() == nil)
                    }.value
                    #expect(iterator.next() == nil, "Resumed after \(prefix) of \(count) elements")
                }
                #expect(Array(values).count == count)
            }

            func checkListing<S: Sequence>(_ values: S) async {
                var saved: S.Iterator?
                await Task { @MainActor in
                    withUnsafeCurrentTask { $0?.cancel() }
                    saved = values.makeIterator()
                }.value
                #expect(saved != nil)
                #expect(saved?.next() == nil)
                await check(values)
            }

            func verify<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ product: G) async where G.VertexDescriptor == Vertex {
                await checkListing(product.vertices())
                await checkListing(product.edges())
                await check(product.outgoingEdges(of: Self.start))
                await check(product.incomingEdges(of: .init(2, 2)))
            }

            func verifyFactors<L: BidirectionalGraph & VertexListGraph & EdgeListGraph, R: BidirectionalGraph & VertexListGraph & EdgeListGraph>(
                _ a: L,
                _ b: R
            ) async where L.VertexDescriptor == Int, R.VertexDescriptor == Int {
                let products = a.products(with: b)
                switch kind {
                    case .cartesian: await verify(products.cartesian())
                    case .tensor: await verify(products.tensor())
                    case .strong: await verify(products.strong())
                    case .lexicographic: await verify(products.lexicographic())
                }
            }

            if left {
                await verifyFactors(view, factor)
            } else {
                await verifyFactors(factor, view)
            }
        }
    }

    extension ProductCancellationTests {
        @MainActor
        @Test(arguments: Kind.allCases, 1 ... 3)
        func interruptedListingsStayEmptyInTheNextTask(_ kind: Kind, stop: Int) async throws {
            let factor = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
            let checked = try factor.withTaskCancellation { $0 }
            var reads = 0
            let filtered = factor.filterVertices { _ in
                reads += 1
                if reads == stop { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }

            func check<G: VertexListGraph & EdgeListGraph>(_ graph: G) async throws where G.VertexDescriptor == Vertex {
                var vertices: G.Vertices?
                await Task { @MainActor in
                    vertices = graph.vertices()
                    #expect(Task.isCancelled)
                }.value
                #expect(reads == stop)
                let saved = try #require(vertices)
                #expect(Array(saved).isEmpty)
                #expect(!saved.contains(Self.start))

                reads = 0
                var edges: G.Edges?
                await Task { @MainActor in
                    edges = graph.edges()
                    #expect(Task.isCancelled)
                }.value
                #expect(reads == stop)
                let listing = try #require(edges)
                #expect(Array(listing).isEmpty)
                #expect(reads == stop)

                // Only the two interrupted listings were discarded.
                #expect(Array(graph.vertices()).count == 9)
                #expect(Array(graph.edges()).count == graph.edgeCount)
            }

            switch kind {
                case .cartesian: try await check(CartesianProductGraph(left: checked, right: filtered))
                case .tensor: try await check(TensorProductGraph(left: checked, right: filtered))
                case .strong: try await check(StrongProductGraph(left: checked, right: filtered))
                // The lexicographic product has already captured its right vertices.
                case .lexicographic: try await check(LexicographicProductGraph(left: filtered, right: checked))
            }
        }
    }
#endif
