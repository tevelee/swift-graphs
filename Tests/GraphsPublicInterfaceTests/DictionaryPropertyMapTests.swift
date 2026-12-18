import Graphs
import Testing

struct DictionaryPropertyMapTests {
    #if compiler(>=6.2)
        @Test func appendingPredecessorsOnlyCopiesSharedRows() {
            final class Row {
                var vertices: [Int] = []
            }

            var predecessors = DictionaryPropertyMap<Int, Row>(defaultValue: Row())
            var copies = 0
            func append(_ vertex: Int, to row: inout Row) {
                if !isKnownUniquelyReferenced(&row) {
                    let copy = Row()
                    copy.vertices = row.vertices
                    row = copy
                    copies += 1
                }
                row.vertices.append(vertex)
            }

            for vertex in 0 ..< 32 {
                append(vertex, to: &predecessors[42])
            }
            #expect(copies == 1)
            let snapshot = predecessors
            for vertex in 32 ..< 64 {
                append(vertex, to: &predecessors[42])
            }
            #expect(copies == 2)
            #expect(predecessors[42].vertices == Array(0 ..< 64))
            #expect(snapshot[42].vertices == Array(0 ..< 32))
            #expect(predecessors[0].vertices.isEmpty)
        }
    #endif

    @Test func mutationPreservesStoredNilAndWritesBackOnThrow() {
        enum Stop: Error { case requested }
        var rows = DictionaryPropertyMap<Int, [Int]?>([0: nil], defaultValue: [1])
        rows[0]?.append(2)
        #expect(rows[0] == nil)
        func appendAndStop(_ row: inout [Int]?) throws {
            row?.append(3)
            throw Stop.requested
        }
        #expect(throws: Stop.requested) { try appendAndStop(&rows[1]) }
        #expect(rows[1] == [1, 3])
        #expect(rows[2] == [1])
    }

    @Test func existingEntriesKeepStoredNilDistinctFromAMissingKey() {
        let labels: [String: String?] = ["sensor": nil]
        var map = DictionaryPropertyMap(labels, defaultValue: "unknown")
        #expect(map["sensor"] == nil)
        #expect(map["other"] == "unknown")
        map["sensor"] = "online"
        #expect(map["sensor"] == "online")
        #expect(labels.values.first == .some(nil))
    }

    @Test func removingEntriesRestoresTheConfiguredDefault() {
        var labels = DictionaryPropertyMap<String, String>(defaultValue: "unknown")
        labels["sensor"] = "online"
        let snapshot = labels
        labels.removeAll()
        #expect(labels["sensor"] == "unknown")
        #expect(snapshot["sensor"] == "online")
    }

    @Test func sparseWorkspaceCanBeReusedFromAnotherSource() {
        let routes = InlineGraph(edges: [(0, 1), (2, 1)])
        var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)

        routes.unweightedDistances(from: 0, storingIn: &distances)
        #expect(distances[0] == 0)
        distances.removeAll(keepingCapacity: true)
        routes.unweightedDistances(from: 2, storingIn: &distances)
        #expect(distances[0] == nil)
        #expect(distances[1] == 1)
        #expect(distances[2] == 0)
    }
}
