import Graphs
import Testing

struct DictionaryPropertyMapTests {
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
