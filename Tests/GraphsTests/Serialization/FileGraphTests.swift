#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct FileGraphTests {
        private enum Surface: UInt8, FileGraphValue, CaseIterable { case paved, gravel, sand }

        /// Runs a test with a file name of its own and removes the file afterwards.
        private func withFile<R>(_ body: (URL) throws -> R) throws -> R {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("FileGraphTests-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: url) }
            return try body(url)
        }

        private func randomRoads(places: Int = 30, roads: Int = 90) -> WeightedGraph<String, UInt> {
            var graph = WeightedGraph<String, UInt>()
            for place in 0 ..< places { graph["Place \(place)"] = () }
            for _ in 0 ..< roads {
                graph.addEdge(from: "Place \(Int.random(in: 0 ..< places))", to: "Place \(Int.random(in: 0 ..< places))", value: .random(in: 0 ... 99))
            }
            return graph
        }

        private struct Row: Equatable {
            var source: String
            var destination: String
            var value: UInt
        }

        private func rows(_ edges: some Sequence<KeyedEdge<String>>, in graph: WeightedGraph<String, UInt>) -> [Row] {
            edges.map { Row(source: $0.source, destination: $0.destination, value: graph[$0]) }
        }

        private func rows<Edges: Sequence>(_ edges: Edges, in graph: FileGraph<String, UInt>) -> [Row] where Edges.Element == FileGraph<String, UInt>.Edge {
            edges.map { Row(source: graph.key(of: $0.source), destination: graph.key(of: $0.destination), value: graph[$0]) }
        }

        @Test func everythingComesBack() throws {
            for _ in 0 ..< 20 {
                let roads = randomRoads()
                let saved = try withFile { url in
                    try roads.save(to: url)
                    return try FileGraph<String, UInt>(contentsOf: url)
                }
                try saved.verify()
                #expect(saved.vertexCount == roads.vertexCount)
                #expect(saved.edgeCount == roads.edgeCount)
                #expect(saved.vertices().map { saved.key(of: $0) } == Array(roads.vertices()))
                #expect(rows(saved.edges(), in: saved) == rows(roads.edges(), in: roads))
                for place in roads.vertices() {
                    let vertex = try #require(saved.vertex(for: place))
                    #expect(saved.key(of: vertex) == place)
                    #expect(rows(saved.outgoingEdges(of: vertex), in: saved) == rows(roads.outgoingEdges(of: place), in: roads))
                    let incoming = rows(saved.incomingEdges(of: vertex), in: saved).map { "\($0)" }.sorted()
                    #expect(incoming == rows(roads.incomingEdges(of: place), in: roads).map { "\($0)" }.sorted())
                    #expect(saved.outDegree(of: vertex) == roads.outDegree(of: place))
                    #expect(saved.inDegree(of: vertex) == roads.inDegree(of: place))
                }
                #expect(saved.vertex(for: "Place 30") == nil)
                #expect(saved.vertex(for: "") == nil)
            }
        }

        @Test func algorithmsRunOnTheFile() throws {
            for _ in 0 ..< 10 {
                let roads = randomRoads()
                let saved = try withFile { url in
                    try roads.save(to: url)
                    return try FileGraph<String, UInt>(contentsOf: url)
                }
                let start = try #require(saved.vertex(for: "Place 0"))
                let reached = Set(saved.reachableVertices(from: start).map { saved.key(of: $0) })
                #expect(reached == roads.reachableVertices(from: "Place 0"))
                let before = Set(saved.reversed().reachableVertices(from: start).map { saved.key(of: $0) })
                #expect(before == roads.reversed().reachableVertices(from: "Place 0"))
                for place in roads.vertices() {
                    let end = try #require(saved.vertex(for: place))
                    #expect(saved.shortestPath(from: start, to: end)?.edges.count == roads.shortestPath(from: "Place 0", to: place)?.edges.count)
                    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                        #expect(
                            saved.shortestDistance(from: start, to: end, weight: .value) == roads.shortestDistance(from: "Place 0", to: place, weight: .value)
                        )
                    #endif
                }
            }
        }

        @Test func edgesCanBeLookedUp() throws {
            let roads: WeightedGraph<String, UInt> = {
                var graph = WeightedGraph<String, UInt>()
                for (index, pair) in [("A", "B"), ("A", "C"), ("A", "B"), ("C", "C")].enumerated() {
                    graph.addEdge(from: pair.0, to: pair.1, value: UInt(index))
                }
                return graph
            }()
            let saved = try withFile { url in
                try roads.save(to: url)
                return try FileGraph<String, UInt>(contentsOf: url)
            }
            let (a, b, c) = (try #require(saved.vertex(for: "A")), try #require(saved.vertex(for: "B")), try #require(saved.vertex(for: "C")))
            #expect(saved.edge(from: a, to: b).map { saved[$0] } == 0)
            #expect(saved.edge(from: c, to: c).map { saved[$0] } == 3)
            #expect(saved.edge(from: b, to: a) == nil)
            #expect(Set(saved.edges()).count == 4)
            #expect(saved.edges().map(\.position) == [0, 1, 2, 3])
            #expect(saved.vertices().map(\.position) == [0, 1, 2])
            #expect(a < b)
        }

        private func roundTrip<Value: FileGraphValue & Equatable>(_ values: [Value]) throws -> Bool {
            var graph = WeightedGraph<Int, Value>()
            for (index, value) in values.enumerated() { graph.addEdge(from: index, to: -index, value: value) }
            let saved = try withFile { url in
                try graph.save(to: url)
                return try FileGraph<Int, Value>(contentsOf: url)
            }
            try saved.verify()
            return saved.edges().map { saved[$0] } == values && saved.edges().map { saved.key(of: $0.source) } == Array(values.indices)
        }

        @Test func everyKindOfNumberCanBeAValue() throws {
            #expect(try roundTrip([Int.min, -1, 0, .max]))
            #expect(try roundTrip([Int8.min, -1, 0, .max]))
            #expect(try roundTrip([Int16.min, -1, 0, .max]))
            #expect(try roundTrip([Int32.min, -1, 0, .max]))
            #expect(try roundTrip([Int64.min, -1, 0, .max]))
            #expect(try roundTrip([UInt.min, 1, .max]))
            #expect(try roundTrip([UInt8.min, 1, .max]))
            #expect(try roundTrip([UInt16.min, 1, .max]))
            #expect(try roundTrip([UInt32.min, 1, .max]))
            #expect(try roundTrip([UInt64.min, 1, .max]))
            #expect(try roundTrip([Float.pi, -0.5, .infinity]))
            #expect(try roundTrip([Double.pi, -0.5, .infinity]))
            #expect(try roundTrip(Surface.allCases))
        }

        @Test func aGraphCanBeSavedWithoutValues() throws {
            let links = InlineGraph(vertices: ["Lonely", "A", "B"], edges: [("A", "B"), ("B", "A")])
            let saved = try withFile { url in
                try links.save(to: url, value: .none)
                return try FileGraph<String, Never>(contentsOf: url)
            }
            try saved.verify()
            #expect(saved.vertices().map { saved.key(of: $0) } == ["Lonely", "A", "B"])
            #expect(saved.edges().map { [$0.source, $0.destination].map { saved.key(of: $0) } } == [["A", "B"], ["B", "A"]])
        }

        @Test func propertiesCanBeKeysAndValues() throws {
            var streets = AdjacencyList()
            let home = streets.addVertex { $0.label = "Home" }
            let park = streets.addVertex { $0.label = "Park" }
            streets.addEdge(from: home, to: park) { $0.weight = 1.5 }
            let saved = try withFile { url in
                try streets.save(to: url, key: { streets[$0].label }, value: .property(\.weight))
                return try FileGraph<String, Double>(contentsOf: url)
            }
            #expect(saved.vertices().map { saved.key(of: $0) } == ["Home", "Park"])
            #expect(saved.edges().map { saved[$0] } == [1.5])
        }

        @Test func anEmptyGraphCanBeSaved() throws {
            let saved = try withFile { url in
                try WeightedGraph<String, UInt>().save(to: url)
                return try FileGraph<String, UInt>(contentsOf: url)
            }
            try saved.verify()
            #expect(saved.vertices().isEmpty)
            #expect(saved.edges().isEmpty)
            #expect(saved.vertex(for: "A") == nil)
        }

        @Test func keysAreFoundWheneverTheyAreEqual() throws {
            let composed = "caf\u{E9}"
            let decomposed = "cafe\u{301}"
            var graph = WeightedGraph<String, UInt>()
            // The last key comes after "h", although its first byte is an "e".
            for key in ["", " ", composed, "zebra", "Zebra", "🚲", "a\nb", "f", "g", "h", "e\u{301}clair"] { graph[key] = () }
            let saved = try withFile { url in
                try graph.save(to: url)
                return try FileGraph<String, UInt>(contentsOf: url)
            }
            for key in graph.vertices() { #expect(saved.vertex(for: key).map { saved.key(of: $0) } == key) }
            #expect(saved.vertex(for: decomposed) == saved.vertex(for: composed))
            #expect(saved.vertex(for: "zebr") == nil)
        }

        private func message(_ body: () throws -> Void) -> String? {
            do {
                try body()
                return nil
            } catch { return "\(error)" }
        }

        @Test func aRepeatedKeyIsReported() throws {
            let links = InlineGraph(edges: [(1, 2), (2, 3)])
            try withFile { url in
                let text = message { try links.save(to: url, key: { $0 / 2 }, value: .none) }
                #expect(text?.contains("'1'") == true)
                #expect(!FileManager.default.fileExists(atPath: url.path))
            }
        }

        @Test func theValueTypeHasToMatch() throws {
            try withFile { url in
                try randomRoads().save(to: url)
                let text = message { _ = try FileGraph<String, Double>(contentsOf: url) }
                #expect(text?.contains("UInt64") == true)
                #expect(text?.contains("Double") == true)
                #expect(message { _ = try FileGraph<String, Never>(contentsOf: url) } != nil)
                #expect(message { _ = try FileGraph<String, Int>(contentsOf: url) } != nil)
                #expect(message { _ = try FileGraph<String, UInt64>(contentsOf: url) } == nil)
            }
        }

        @Test func theKeyTypeIsVerified() throws {
            try withFile { url in
                try randomRoads().save(to: url)
                let wrong = try FileGraph<Int, UInt>(contentsOf: url)
                #expect(message { try wrong.verify() }?.contains("Place 0") == true)
            }
        }

        @Test func otherFilesAreRejected() throws {
            try withFile { url in
                #expect(message { _ = try FileGraph<String, UInt>(contentsOf: url) } != nil)
                for text in ["", "{}", String(repeating: "Not a graph. ", count: 100)] {
                    try Data(text.utf8).write(to: url)
                    #expect(message { _ = try FileGraph<String, UInt>(contentsOf: url) }?.contains("not a saved graph") == true)
                }
            }
        }

        /// Reads everything a caller can reach. This stops the program if a damaged part gets through.
        private func readAll(_ graph: FileGraph<String, UInt>) -> Int {
            var total = 0
            for vertex in graph.vertices() {
                total &+= graph.key(of: vertex).count
                for edge in graph.outgoingEdges(of: vertex) { total &+= Int(truncatingIfNeeded: graph[edge]) &+ edge.destination.position }
                for edge in graph.incomingEdges(of: vertex) { total &+= Int(truncatingIfNeeded: graph[edge]) &+ edge.source.position }
            }
            for edge in graph.edges() { total &+= edge.position }
            return total &+ (graph.vertex(for: "Place 1")?.position ?? 0)
        }

        @Test func aDamagedFileIsNoticed() throws {
            try withFile { url in
                try randomRoads(places: 5, roads: 8).save(to: url)
                let intact = try Data(contentsOf: url)
                var noticed = 0
                for length in 0 ..< intact.count {
                    try intact.prefix(length).write(to: url)
                    let text = message { _ = try FileGraph<String, UInt>(contentsOf: url) }
                    #expect(text != nil, "A file cut to \(length) bytes was opened")
                }
                for index in intact.indices {
                    for flip in [0x01, 0x80, 0xFF] as [UInt8] {
                        var damaged = intact
                        damaged[index] ^= flip
                        try damaged.write(to: url)
                        do {
                            let graph = try FileGraph<String, UInt>(contentsOf: url)
                            try graph.verify()
                            // A changed value or letter still makes a valid graph.
                            _ = readAll(graph)
                        } catch { noticed += 1 }
                    }
                }
                #expect(noticed > intact.count)
            }
        }

        /// Files outlive versions of the library. If this fails, readers of the old format still have to open this file.
        @Test func theFormatStaysTheSame() throws {
            var roads = WeightedGraph<String, UInt16>()
            roads.addEdge(from: "B", to: "A", value: 258)
            roads.addEdge(from: "B", to: "Café", value: 7)
            roads.addEdge(from: "A", to: "A", value: .max)
            let expected = """
                iVNHRg0KGgoBAAAAAAAAAAMAAAAAAAAAAwAAAAAAAABVSW50MTYAALgAAAAAAAAAEAAAAAAAAADIAAAAAAAAAAwAAAAAAAAA2AAAAAAAAAAMAAAAAAAAAOgA\
                AAAAAAAAEAAAAAAAAAD4AAAAAAAAAAwAAAAAAAAACAEAAAAAAAAGAAAAAAAAABABAAAAAAAAIAAAAAAAAAAwAQAAAAAAAAcAAAAAAAAAOAEAAAAAAAAMAAAA\
                AAAAAAAAAAACAAAAAwAAAAMAAAAAAAAAAAAAAAEAAAAAAAAAAQAAAAIAAAABAAAAAAAAAAAAAAAAAAAAAgAAAAMAAAAAAAAAAgAAAAEAAAAAAAAAAgEHAP//\
                AAAAAAAAAAAAAAEAAAAAAAAAAgAAAAAAAAAHAAAAAAAAAEJBQ2Fmw6kAAQAAAAAAAAACAAAA
                """
            try withFile { url in
                try roads.save(to: url)
                #expect(try Data(contentsOf: url).base64EncodedString() == expected)

                try #require(Data(base64Encoded: expected)).write(to: url)
                let saved = try FileGraph<String, UInt16>(contentsOf: url)
                try saved.verify()
                #expect(saved.vertices().map { saved.key(of: $0) } == ["B", "A", "Café"])
                #expect(saved.edges().map { saved[$0] } == [258, 7, .max])
                #expect(saved.description == "3 vertices and 3 edges in a file")
            }
        }

        @Test func savingAgainLeavesAnOpenGraphAlone() throws {
            try withFile { url in
                let old = randomRoads()
                try old.save(to: url)
                let open = try FileGraph<String, UInt>(contentsOf: url)
                try randomRoads(places: 3, roads: 2).save(to: url)
                #expect(rows(open.edges(), in: open) == rows(old.edges(), in: old))
                #expect(try FileGraph<String, UInt>(contentsOf: url).vertexCount == 3)
            }
        }

        @Test func tasksCanShareAGraph() async throws {
            let roads = randomRoads()
            let saved = try withFile { url in
                try roads.save(to: url)
                return try FileGraph<String, UInt>(contentsOf: url)
            }
            let start = try #require(saved.vertex(for: "Place 0"))
            let expected = roads.reachableVertices(from: "Place 0").count
            await withTaskGroup(of: Int.self) { group in
                for _ in 0 ..< 8 { group.addTask { saved.reachableVertices(from: start).count } }
                for await count in group { #expect(count == expected) }
            }
        }
    }
#endif
