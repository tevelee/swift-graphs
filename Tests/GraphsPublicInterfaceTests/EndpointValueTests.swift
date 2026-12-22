import Graphs
import Testing

/// A graph with at most one edge per pair reads and writes like a dictionary keyed by the two endpoints.
struct EndpointValueTests {
    private var roads = WeightedGraph<String, UInt> {
        ("SF", "LA", 380)
        ("SF", "Vegas", 570)
    }

    @Test func readsTheValueBetweenTwoVertices() {
        #expect(roads[from: "SF", to: "LA"] == 380)
        #expect(roads[from: "LA", to: "SF"] == nil, "An edge has a direction")
        #expect(roads[from: "SF", to: "Reno"] == nil)
        #expect(roads[from: "SF", to: "Reno", default: 0] == 0)
        #expect(roads[from: "SF", to: "LA", default: 0] == 380)
        #expect(roads.vertexCount == 3, "Reading adds nothing")
    }

    @Test mutating func assigningReplacesTheValueAndKeepsTheEdge() throws {
        let edge = try #require(roads.edge(from: "SF", to: "LA"))
        roads[from: "SF", to: "LA"] = 400
        #expect(roads[edge] == 400)
        #expect(roads.edgeCount == 2)
    }

    @Test mutating func assigningToANewPairAddsTheEdge() {
        roads[from: "Vegas", to: "Reno"] = 440
        #expect(roads[from: "Vegas", to: "Reno"] == 440)
        #expect(Array(roads.vertices()) == ["SF", "LA", "Vegas", "Reno"])
        #expect(roads.edgeCount == 3)
    }

    @Test mutating func assigningNilRemovesTheEdge() {
        roads[from: "SF", to: "LA"] = nil
        roads[from: "LA", to: "Reno"] = nil
        #expect(roads[from: "SF", to: "LA"] == nil)
        #expect(roads.edgeCount == 1)
        #expect(Array(roads.vertices()) == ["SF", "LA", "Vegas"], "The vertices stay")
    }

    @Test mutating func countsRepeatedPairs() {
        var trips = WeightedGraph<String, Int>()
        for (start, end) in [("Mill", "Park"), ("Park", "Mill"), ("Mill", "Park"), ("Mill", "Mill")] {
            trips[from: start, to: end, default: 0] += 1
        }
        #expect(trips.edgeCount == 3)
        #expect(trips[from: "Mill", to: "Park"] == 2)
        #expect(trips[from: "Park", to: "Mill"] == 1)
        #expect(trips[from: "Mill", to: "Mill"] == 1)
        roads[from: "SF", to: "LA"]? += 5
        #expect(roads[from: "SF", to: "LA"] == 385)
    }

    @Test func parallelEdgesUseTheEarliest() {
        var tracks = WeightedGraph<String, Int> {
            ("A", "B", 1)
            ("A", "B", 2)
        }
        #expect(tracks[from: "A", to: "B"] == 1)
        tracks[from: "A", to: "B"] = 7
        tracks[from: "A", to: "B", default: 0] += 1
        #expect(tracks.edges(from: "A", to: "B").map { tracks[$0] } == [8, 2])
        tracks[from: "A", to: "B"] = nil
        #expect(tracks[from: "A", to: "B"] == nil, "Reading after assigning nil gives nil")
        #expect(tracks.edgeCount == 0)
    }

    @Test func graphsWithVertexValuesKeepThem() {
        var modules = KeyedGraph<String, Int, [String]>()
        modules["App"] = 1
        modules["Core"] = 4
        modules[from: "App", to: "Core"] = ["build"]
        modules[from: "App", to: "Core"]?.append("test")
        modules[from: "Core", to: "App", default: []].append("plugin")
        #expect(modules[from: "App", to: "Core"] == ["build", "test"])
        #expect(modules[from: "Core", to: "App"] == ["plugin"])
        #expect(modules["Core"] == 4)
    }

    @Test func behavesLikeADictionaryOfPairs() {
        var random = SystemRandomNumberGenerator()
        for _ in 0 ..< 50 {
            var graph = WeightedGraph<Int, Int>()
            var model: [Pair<Int, Int>: Int] = [:]
            var log: [String] = []
            for _ in 0 ..< 60 {
                let source = Int.random(in: 0 ..< 5, using: &random)
                let destination = Int.random(in: 0 ..< 5, using: &random)
                let pair = Pair(source, destination)
                switch Int.random(in: 0 ..< 3, using: &random) {
                    case 0:
                        graph[from: source, to: destination] = log.count
                        model[pair] = log.count
                    case 1:
                        graph[from: source, to: destination, default: 100] += 1
                        model[pair, default: 100] += 1
                    default:
                        graph[from: source, to: destination] = nil
                        model[pair] = nil
                }
                log.append("\(pair)")
            }
            let stored = Dictionary(uniqueKeysWithValues: graph.edges().map { (Pair($0.source, $0.destination), graph[$0]) })
            #expect(stored == model, "after \(log)")
        }
    }
}
