#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct PackedGraphTests {
        private enum Surface: UInt8, PackedGraphValue, CaseIterable { case paved, gravel, sand }

        /// Runs a test with a file name of its own and removes the file afterwards.
        private func withFile<R>(_ body: (URL) throws -> R) throws -> R {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("PackedGraphTests-\(UUID().uuidString)")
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

        private func rows<Edges: Sequence>(_ edges: Edges, in graph: PackedGraph<String, UInt>) -> [Row] where Edges.Element == PackedGraph<String, UInt>.Edge {
            edges.map { Row(source: graph.key(of: $0.source), destination: graph.key(of: $0.destination), value: graph[$0]) }
        }

        @Test func everythingComesBack() throws {
            for _ in 0 ..< 20 {
                let roads = randomRoads()
                let packed = try roads.packed()
                try packed.verify()
                #expect(packed.vertexCount == roads.vertexCount)
                #expect(packed.edgeCount == roads.edgeCount)
                #expect(packed.vertices().map { packed.key(of: $0) } == Array(roads.vertices()))
                #expect(rows(packed.edges(), in: packed) == rows(roads.edges(), in: roads))
                for place in roads.vertices() {
                    let vertex = try #require(packed.vertex(for: place))
                    #expect(packed.key(of: vertex) == place)
                    #expect(rows(packed.outgoingEdges(of: vertex), in: packed) == rows(roads.outgoingEdges(of: place), in: roads))
                    let incoming = rows(packed.incomingEdges(of: vertex), in: packed).map { "\($0)" }.sorted()
                    #expect(incoming == rows(roads.incomingEdges(of: place), in: roads).map { "\($0)" }.sorted())
                    #expect(packed.outDegree(of: vertex) == roads.outDegree(of: place))
                    #expect(packed.inDegree(of: vertex) == roads.inDegree(of: place))
                }
                #expect(packed.vertex(for: "Place 30") == nil)
                #expect(packed.vertex(for: "") == nil)
            }
        }

        @Test func algorithmsRunOnIt() throws {
            for _ in 0 ..< 10 {
                let roads = randomRoads()
                let packed = try roads.packed()
                let start = try #require(packed.vertex(for: "Place 0"))
                let reached = Set(packed.reachableVertices(from: start).map { packed.key(of: $0) })
                #expect(reached == roads.reachableVertices(from: "Place 0"))
                let before = Set(packed.reversed().reachableVertices(from: start).map { packed.key(of: $0) })
                #expect(before == roads.reversed().reachableVertices(from: "Place 0"))
                for place in roads.vertices() {
                    let end = try #require(packed.vertex(for: place))
                    #expect(packed.shortestPath(from: start, to: end)?.edges.count == roads.shortestPath(from: "Place 0", to: place)?.edges.count)
                    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
                        #expect(
                            packed.shortestDistance(from: start, to: end, weight: .value) == roads.shortestDistance(from: "Place 0", to: place, weight: .value)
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
            let packed = try roads.packed()
            let (a, b, c) = (try #require(packed.vertex(for: "A")), try #require(packed.vertex(for: "B")), try #require(packed.vertex(for: "C")))
            #expect(packed.edge(from: a, to: b).map { packed[$0] } == 0)
            #expect(packed.edge(from: c, to: c).map { packed[$0] } == 3)
            #expect(packed.edge(from: b, to: a) == nil)
            #expect(Set(packed.edges()).count == 4)
            #expect(packed.edges().map(\.position) == [0, 1, 2, 3])
            #expect(packed.vertices().map(\.position) == [0, 1, 2])
            #expect(a < b)
        }

        private func roundTrip<Value: PackedGraphValue & Equatable>(_ values: [Value]) throws -> Bool {
            var graph = WeightedGraph<Int, Value>()
            for (index, value) in values.enumerated() { graph.addEdge(from: index, to: -index, value: value) }
            let packed = try graph.packed()
            try packed.verify()
            return packed.edges().map { packed[$0] } == values && packed.edges().map { packed.key(of: $0.source) } == Array(values.indices)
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

        @Test func aGraphCanBePackedWithoutValues() throws {
            let links = InlineGraph(vertices: ["Lonely", "A", "B"], edges: [("A", "B"), ("B", "A")])
            let packed = try links.packed(value: .none)
            try packed.verify()
            #expect(packed.vertices().map { packed.key(of: $0) } == ["Lonely", "A", "B"])
            #expect(packed.edges().map { [$0.source, $0.destination].map { packed.key(of: $0) } } == [["A", "B"], ["B", "A"]])
        }

        @Test func propertiesCanBeKeysAndValues() throws {
            var streets = AdjacencyList()
            let home = streets.addVertex { $0.label = "Home" }
            let park = streets.addVertex { $0.label = "Park" }
            streets.addEdge(from: home, to: park) { $0.weight = 1.5 }
            let packed = try streets.packed(key: { streets[$0].label }, value: .property(\.weight))
            #expect(packed.vertices().map { packed.key(of: $0) } == ["Home", "Park"])
            #expect(packed.edges().map { packed[$0] } == [1.5])
        }

        @Test func anEmptyGraphCanBePacked() throws {
            let packed = try WeightedGraph<String, UInt>().packed()
            try packed.verify()
            #expect(packed.vertices().isEmpty)
            #expect(packed.edges().isEmpty)
            #expect(packed.vertex(for: "A") == nil)
        }

        @Test func keysAreFoundWheneverTheyAreEqual() throws {
            let composed = "caf\u{E9}"
            let decomposed = "cafe\u{301}"
            var graph = WeightedGraph<String, UInt>()
            // The last key comes after "h", although its first byte is an "e".
            for key in ["", " ", composed, "zebra", "Zebra", "🚲", "a\nb", "f", "g", "h", "e\u{301}clair"] { graph[key] = () }
            let packed = try graph.packed()
            for key in graph.vertices() { #expect(packed.vertex(for: key).map { packed.key(of: $0) } == key) }
            #expect(packed.vertex(for: decomposed) == packed.vertex(for: composed))
            #expect(packed.vertex(for: "zebr") == nil)
        }

        private func message(_ body: () throws -> Void) -> String? {
            do {
                try body()
                return nil
            } catch { return "\(error)" }
        }

        @Test func aRepeatedKeyIsReported() throws {
            let links = InlineGraph(edges: [(1, 2), (2, 3)])
            let text = message { _ = try links.packed(key: { $0 / 2 }, value: .none) }
            #expect(text?.contains("'1'") == true)
        }

        @Test func theValueTypeHasToMatch() throws {
            let data = try randomRoads().packed().data
            let text = message { _ = try PackedGraph<String, Double>(data) }
            #expect(text?.contains("UInt64") == true)
            #expect(text?.contains("Double") == true)
            #expect(message { _ = try PackedGraph<String, Never>(data) } != nil)
            #expect(message { _ = try PackedGraph<String, Int>(data) } != nil)
            #expect(message { _ = try PackedGraph<String, UInt64>(data) } == nil)
        }

        @Test func theKeyTypeIsVerified() throws {
            let wrong = try PackedGraph<Int, UInt>(randomRoads().packed().data)
            #expect(message { try wrong.verify() }?.contains("Place 0") == true)
        }

        // MARK: - Data and files

        @Test func aGraphWorksOnAnyData() throws {
            let roads = randomRoads()
            let bytes = try roads.packed().data
            // Data that is part of something larger can start at any address.
            for offset in 0 ..< 9 {
                let whole = Data(repeating: 0xFF, count: offset) + bytes
                let packed = try PackedGraph<String, UInt>(whole.dropFirst(offset))
                try packed.verify()
                #expect(rows(packed.edges(), in: packed) == rows(roads.edges(), in: roads))
                #expect(packed.vertices().map { packed.key(of: $0) } == Array(roads.vertices()))
                #expect(packed.vertex(for: "Place 7").map { packed.key(of: $0) } == "Place 7")
                #expect(packed.data == bytes)
            }
        }

        #if canImport(Darwin)
            @Test func theBytesAreShared() throws {
                func address(_ data: Data) -> UnsafeRawPointer { (data as NSData).bytes }
                let bytes = try randomRoads().packed().data
                #expect(address(try PackedGraph<String, UInt>(bytes).data) == address(bytes))
            }
        #endif

        @Test func aGraphKeepsItsBytes() throws {
            let roads = randomRoads()
            var bytes = try roads.packed().data
            let packed = try PackedGraph<String, UInt>(bytes)
            for index in bytes.indices { bytes[index] = 0 }
            try packed.verify()
            #expect(rows(packed.edges(), in: packed) == rows(roads.edges(), in: roads))
        }

        @Test func theBytesGoAwayWithTheGraph() throws {
            final class Flag: @unchecked Sendable { var isSet = false }
            let released = Flag()
            let bytes = try randomRoads().packed().data
            do {
                let memory = UnsafeMutableRawBufferPointer.allocate(byteCount: bytes.count, alignment: 8)
                memory.copyBytes(from: bytes)
                let data = try Data(
                    bytesNoCopy: #require(memory.baseAddress),
                    count: memory.count,
                    deallocator: .custom { memory, _ in
                        memory.deallocate()
                        released.isSet = true
                    }
                )
                #expect(try PackedGraph<String, UInt>(data).vertexCount == 30)
            }
            #expect(released.isSet)
        }

        @Test func aFileHoldsTheSameBytes() throws {
            try withFile { url in
                let roads = randomRoads()
                let packed = try roads.packed()
                try packed.write(to: url)
                #expect(try Data(contentsOf: url) == packed.data)
                let opened = try PackedGraph<String, UInt>(contentsOf: url)
                try opened.verify()
                #expect(opened.data == packed.data)
                #expect(rows(opened.edges(), in: opened) == rows(roads.edges(), in: roads))
            }
        }

        #if os(macOS) || os(Linux)
            @Test func aFileStaysOnDisk() throws {
                try withFile { url in
                    try randomRoads().packed().write(to: url)
                    let packed = try PackedGraph<String, UInt>(contentsOf: url)
                    // Ask the system which file the memory of the graph belongs to.
                    #if os(macOS)
                        let address = UInt64(UInt(bitPattern: (packed.data as NSData).bytes))
                        var path = [UInt8](repeating: 0, count: 4096)
                        let count = proc_regionfilename(getpid(), address, &path, UInt32(path.count))
                        let mapped = String(bytes: path.prefix(Int(count)), encoding: .utf8)
                    #else
                        let maps = try FileHandle(forReadingFrom: URL(fileURLWithPath: "/proc/self/maps")).readDataToEndOfFile()
                        let mapped = String(bytes: maps, encoding: .utf8)
                    #endif
                    #expect(mapped?.contains(url.lastPathComponent) == true)
                    #expect(packed.vertexCount == 30)
                }
            }
        #endif

        @Test func aFolderIsNotAGraph() {
            #expect(message { _ = try PackedGraph<String, UInt>(contentsOf: FileManager.default.temporaryDirectory) } != nil)
        }

        @Test func otherDataIsRejected() throws {
            try withFile { url in
                #expect(message { _ = try PackedGraph<String, UInt>(contentsOf: url) } != nil)
                for text in ["", "{}", String(repeating: "Not a graph. ", count: 100)] {
                    let data = Data(text.utf8)
                    #expect(message { _ = try PackedGraph<String, UInt>(data) }?.contains("not a packed graph") == true)
                    try data.write(to: url)
                    #expect(message { _ = try PackedGraph<String, UInt>(contentsOf: url) }?.contains("not a packed graph") == true)
                }
            }
        }

        /// Reads everything a caller can reach. This stops the program if a damaged part gets through.
        private func readAll(_ graph: PackedGraph<String, UInt>) -> Int {
            var total = 0
            for vertex in graph.vertices() {
                total &+= graph.key(of: vertex).count
                for edge in graph.outgoingEdges(of: vertex) { total &+= Int(truncatingIfNeeded: graph[edge]) &+ edge.destination.position }
                for edge in graph.incomingEdges(of: vertex) { total &+= Int(truncatingIfNeeded: graph[edge]) &+ edge.source.position }
            }
            for edge in graph.edges() { total &+= edge.position }
            return total &+ (graph.vertex(for: "Place 1")?.position ?? 0)
        }

        @Test func damageIsNoticed() throws {
            let intact = try randomRoads(places: 5, roads: 8).packed().data
            var noticed = 0
            for length in 0 ..< intact.count {
                let text = message { _ = try PackedGraph<String, UInt>(intact.prefix(length)) }
                #expect(text != nil, "Data cut to \(length) bytes was accepted")
            }
            for index in intact.indices {
                for flip in [0x01, 0x80, 0xFF] as [UInt8] {
                    var damaged = intact
                    damaged[index] ^= flip
                    do {
                        let graph = try PackedGraph<String, UInt>(damaged)
                        try graph.verify()
                        // A changed value or letter still makes a valid graph.
                        _ = readAll(graph)
                    } catch { noticed += 1 }
                }
            }
            #expect(noticed > intact.count)
        }

        /// Files outlive versions of the library. If this fails, readers of the old format still have to accept these bytes.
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
            #expect(try roads.packed().data.base64EncodedString() == expected)

            let packed = try PackedGraph<String, UInt16>(#require(Data(base64Encoded: expected)))
            try packed.verify()
            #expect(packed.vertices().map { packed.key(of: $0) } == ["B", "A", "Café"])
            #expect(packed.edges().map { packed[$0] } == [258, 7, .max])
            #expect(packed.description == "3 vertices and 3 edges")
        }

        @Test func writingAgainLeavesAnOpenGraphAlone() throws {
            func fileNumber(_ url: URL) throws -> NSNumber? { try FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? NSNumber }
            try withFile { url in
                let old = randomRoads()
                try old.packed().write(to: url)
                let open = try PackedGraph<String, UInt>(contentsOf: url)
                let oldFile = try fileNumber(url)
                try randomRoads(places: 3, roads: 2).packed().write(to: url)
                #expect(rows(open.edges(), in: open) == rows(old.edges(), in: old))
                #expect(try PackedGraph<String, UInt>(contentsOf: url).vertexCount == 3)
                // macOS can show the old bytes even if the same file is overwritten. Other systems do not.
                #expect(try fileNumber(url) != oldFile)
            }
        }

        @Test func tasksCanShareAGraph() async throws {
            let roads = randomRoads()
            let packed = try roads.packed()
            let start = try #require(packed.vertex(for: "Place 0"))
            let expected = roads.reachableVertices(from: "Place 0").count
            await withTaskGroup(of: Int.self) { group in
                for _ in 0 ..< 8 { group.addTask { packed.reachableVertices(from: start).count } }
                for await count in group { #expect(count == expected) }
            }
        }
    }
#endif
