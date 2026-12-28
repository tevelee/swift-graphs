#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct SinglePassDrawingTests {
        typealias Input = SinglePassPlanarityTests.Input
        typealias Embedding = LeftRightPlanarEmbedding<Input>
        static let arcs = [(0, 1), (1, 0), (1, 2), (2, 0), (3, 4), (0, 0)]

        @Test func explicitEmbeddingKeepsVertexOrderAndReadsEachListingOnce() throws {
            let expected = try #require(Input(6, Self.arcs).planarDrawing())
            let input = Input(6, Self.arcs)
            let drawing = input.planarDrawing(using: .chrobakPayne().embedding(using: .leftRight()))
            #expect(drawing?.positions == expected.positions)
            #expect(input.vertexReads == 1 && input.edgeReads == 1)
            #expect(input.sources == Array(Self.arcs.indices))
        }

        @Test(arguments: [false, true])
        func nestedObservationsKeepTheirOrder(nonplanar: Bool) {
            let arcs = nonplanar ? SinglePassPlanarityTests.bipartite : Self.arcs
            let input = Input(6, arcs)
            var events: [String] = []
            let embedding = Embedding().observing { event in
                switch event {
                    case .started: events.append("embedding")
                    case .planarFound(let value):
                        #expect(value.rotationSystem == Input(6, arcs).planarEmbedding().embedding?.rotationSystem)
                        events.append("rotation")
                    case .nonPlanarFound(let certificate):
                        #expect(certificate.edgeCount == 9)
                        events.append("certificate")
                }
            }.observing { _ in events.append("second") }
            let drawing = ChrobakPayne<Input>().embedding(using: embedding).observing { event in
                switch event {
                    case .started: events.append("drawing")
                    case .drawingFound: events.append("coordinates")
                    case .nonPlanarFound: events.append("rejected")
                }
            }
            let result = input.planarDrawing(using: drawing)
            #expect(result?.positions == Input(6, arcs).planarDrawing()?.positions)
            #expect(input.vertexReads == 1 && input.edgeReads == 1)
            #expect(input.destinations == Array(arcs.indices))
            let expected = ["drawing", "embedding", "second", nonplanar ? "certificate" : "rotation", "second", nonplanar ? "rejected" : "coordinates"]
            #expect(events == expected)
        }

        @Test(arguments: [false, true])
        func cancellingAnEmbeddingEventStopsTheOuterDrawing(atResult: Bool) async {
            await Task {
                let input = Input(6, Self.arcs)
                var outerEvents = 0
                let result = try? input.withTaskCancellation { graph in
                    let embedding = LeftRightPlanarEmbedding<CancellableGraphView<Input>>().observing { event in
                        if case .started = event, atResult { return }
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    _ = graph.planarDrawing(using: .chrobakPayne().embedding(using: embedding).observing { _ in outerEvents += 1 })
                    return true
                }
                #expect(result == nil && outerEvents == 1)
                #expect(input.vertexReads == (atResult ? 1 : 0))
                #expect(input.edgeReads == input.vertexReads)
            }.value
        }

        @Test func tiedOuterFaceVerticesUseTheSameOrderAcrossDrawings() throws {
            // K₂,₃ and an isolate. Several outer vertices can be removed next.
            let arcs = [(0, 2), (0, 3), (0, 4), (1, 2), (1, 3), (1, 4)]
            let expected = try #require(Input(6, arcs).planarDrawing())
            for _ in 0 ..< 32 {
                let strategy = Embedding().observing { _ in }
                let drawing = Input(6, arcs).planarDrawing(using: .chrobakPayne().embedding(using: strategy))
                try #require(drawing?.positions == expected.positions)
            }
        }

        struct Saved: PlanarEmbeddingAlgorithm {
            typealias Graph = Input
            typealias Event = Embedding.Event
            let result: PlanarEmbeddingResult<Int>

            func planarEmbedding(in graph: Input, observation: AlgorithmObservation<Event>?) -> PlanarEmbeddingResult<Int> {
                switch result {
                    case .planar(let rotation): observation?.receive(.planarFound(rotation))
                    case .nonPlanar(let certificate): observation?.receive(.nonPlanarFound(certificate))
                }
                return result
            }
        }

        @Test func customRotationsStillHaveToMatchTheGraph() throws {
            let rotation = try #require(Input(6, Self.arcs).planarEmbedding().embedding)
            var events = 0
            let strategy = Saved(result: .planar(rotation)).observing { _ in events += 1 }
            var results: [String] = []
            let drawing = ChrobakPayne<Input>().embedding(using: strategy).observing { event in
                switch event {
                    case .started: results.append("start")
                    case .drawingFound: results.append("drawing")
                    case .nonPlanarFound: results.append("nonplanar")
                }
            }
            #expect(Input(6, Self.arcs).planarDrawing(using: drawing)?.positions.count == 6)
            let other = Input(6, [(0, 1)])
            #expect(other.planarDrawing(using: drawing) == nil)
            #expect(other.vertexReads == 1 && other.edgeReads == 1)
            #expect(results == ["start", "drawing", "start"])
            #expect(events == 2)
        }

        @Test func onlyAnObstructionReportsNonplanarity() {
            let malformed = PlanarEmbedding(rotationSystem: [0: [1], 1: []])
            let obstruction = Input(6, SinglePassPlanarityTests.bipartite).planarEmbedding()
            var reports = 0
            func draw(_ input: Input, _ result: PlanarEmbeddingResult<Int>) -> PlanarDrawing<Int>? {
                let strategy = ChrobakPayne<Input>().embedding(using: Saved(result: result))
                return input.planarDrawing(using: strategy.observing(ChrobakPayne<Input>.EventCases.nonPlanarFound) { reports += 1 })
            }

            #expect(draw(Input(2, [(0, 1)]), .planar(malformed)) == nil)
            #expect(reports == 0)
            let input = Input(6, SinglePassPlanarityTests.bipartite)
            #expect(draw(input, obstruction) == nil)
            #expect(reports == 1)
            #expect(input.vertexReads == 0 && input.edgeReads == 0)
        }
    }
#endif
