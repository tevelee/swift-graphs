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

    @Test func genericRemovalErasesEntriesWithoutBuildingFallbackValues() {
        var evaluations = 0
        func fallback() -> String?? {
            evaluations += 1
            return .some("fallback")
        }
        func clear(_ map: inout some MutablePropertyMap<Int, String??>) {
            for key in [1, 2, 3] {
                map.removeValue(forKey: key, defaultValue: fallback())
            }
        }

        var labels: [Int: String?] = [1: "open", 2: nil, 4: "closed"]
        let snapshot = labels.propertyMap
        clear(&labels.propertyMap)
        #expect(labels == [4: "closed"])
        #expect(evaluations == 0)
        #expect(snapshot[1] == "open" && snapshot[2] == .some(nil))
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
