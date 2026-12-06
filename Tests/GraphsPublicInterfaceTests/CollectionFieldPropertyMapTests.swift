import Graphs
import Testing

struct CollectionFieldPropertyMapTests {
    private struct Station {
        var name: String
        var hops: Int?
    }

    private struct Stop {
        let slot: Int
    }

    @Test func graphWritesToASliceUsingDomainKeys() {
        let stops = ["unused", "depot", "junction", "terminal", "isolated"].map { Station(name: $0) }
        var stations = stops[1...]
        let graph = LazyIncidenceGraph { (stop: Stop) -> [Stop] in
            stop.slot < 3 ? [Stop(slot: stop.slot + 1)] : []
        }

        let terminal = stations.withPropertyMap(for: \.hops, index: \Stop.slot) { hops in
            graph.unweightedDistances(from: Stop(slot: 1), storingIn: &hops)
            return hops[Stop(slot: 3)]
        }

        #expect(terminal == 2)
        #expect(stations.map(\.hops) == [0, 1, 2, nil])
        #expect(stations[3].name == "terminal")
        #expect(stops[3].hops == nil)
    }

    @Test func writesSurviveThrowingFromTheBodyWithNativeCollectionIndices() throws {
        enum Failure: Error { case interrupted }
        var stations = ["station": Station(name: "terminal")]
        let index = try #require(stations.index(forKey: "station"))
        #expect(throws: Failure.interrupted) {
            try stations.values.withPropertyMap(for: \.hops) { hops in
                hops[index] = 4
                throw Failure.interrupted
            }
        }
        #expect(stations["station"]?.hops == 4)
    }
}
