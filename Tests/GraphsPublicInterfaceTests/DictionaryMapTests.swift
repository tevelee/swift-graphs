import Graphs
import Testing

struct DictionaryMapTests {
    @Test func aSearchWritesOnlyReachableVerticesBackToTheDictionary() {
        let routes = InlineGraph(edges: [("Depot", "Park"), ("Park", "School"), ("Port", "Beach")])
        var hops: [String: Int] = [:]
        routes.unweightedDistances(from: "Depot", storingIn: &hops.propertyMap)
        #expect(hops == ["Depot": 0, "Park": 1, "School": 2])
        let snapshot = hops.propertyMap
        hops.propertyMap["Park"] = nil
        #expect(hops["Park"] == nil)
        #expect(snapshot["Park"] == 1)
        #expect(snapshot["Port"] == nil)
    }

    @Test func presentNilIsDistinctFromRemovingTheEntry() {
        var labels: [Int: String?] = [:]
        labels.propertyMap[1] = .some(nil)
        #expect(labels.keys.contains(1))
        #expect(labels.propertyMap[1] == .some(nil))
        labels.propertyMap[1] = nil
        #expect(labels.isEmpty)
    }

    @Test func removingASparseEntryNeverInstallsTheFallback() {
        var evaluations = 0
        func fallback() -> String?? {
            evaluations += 1
            return "fallback"
        }
        func remove(_ key: Int, from map: inout some MutablePropertyMap<Int, String??>) {
            map.removeValue(forKey: key, defaultValue: fallback())
        }

        var labels: [Int: String?] = [1: "old", 2: nil, 3: "keep"]
        let snapshot = labels.propertyMap
        remove(1, from: &labels.propertyMap)
        remove(2, from: &labels.propertyMap)
        remove(4, from: &labels.propertyMap)

        #expect(labels == [3: "keep"])
        #expect(evaluations == 0)
        #expect(snapshot[1] == "old")
        #expect(snapshot[2] == .some(nil))
    }

    @Test func writesSurviveThrowingOutOfAnInoutOperation() {
        enum Stop: Error { case done }
        func edit(_ map: inout some MutablePropertyMap<String, Int?>) throws {
            map["new"] = 1
            map["old"] = nil
            throw Stop.done
        }
        var values = ["old": 2]
        #expect(throws: Stop.self) { try edit(&values.propertyMap) }
        #expect(values == ["new": 1])
    }
}
