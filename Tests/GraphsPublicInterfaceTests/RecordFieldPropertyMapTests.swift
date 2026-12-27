import Graphs
import Testing

struct RecordFieldPropertyMapTests {
    private struct Service {
        let id: String
        var team: String?
        var hops: Int?
    }

    @Test func aSearchUpdatesExistingRecordsAndInsertsOnlyOnWrite() {
        let network = InlineGraph(edges: [("frontend", "auth"), ("auth", "store")])
        var catalog = ["auth": Service(id: "auth", team: "identity"), "archive": Service(id: "archive")]
        func newService(id: String) -> Service { Service(id: id) }
        let distance = catalog.withPropertyMap(for: \.hops, default: newService(id:)) { hops in
            #expect(hops["unknown"] == nil)
            network.unweightedDistances(from: "frontend", storingIn: &hops)
            return hops["store"]
        }
        #expect(distance == 2)
        #expect(catalog["auth"]?.team == "identity")
        #expect(catalog["auth"]?.hops == 1)
        #expect(catalog["store"]?.id == "store")
        #expect(catalog["archive"]?.hops == nil)
        #expect(catalog["unknown"] == nil)
    }

    @Test func anInPlaceEditUsesTheRecordItInserts() {
        struct Stop {
            let number: Int
            var trips: Int
        }
        var calls: [String] = []
        var stops: [String: Stop] = [:]
        func makeStop(_ name: String) -> Stop {
            calls.append(name)
            return Stop(number: calls.count, trips: calls.count * 100)
        }
        func countTrip(_ trips: inout some MutablePropertyMap<String, Int>) {
            trips["Depot"] += 1
        }

        stops.withPropertyMap(for: \.trips, default: makeStop) { trips in
            #expect(trips["Park"] == 100)
            countTrip(&trips)
            countTrip(&trips)
            trips["Terminal"] = 7
        }
        #expect(calls == ["Park", "Depot", "Terminal"])
        #expect(stops["Park"] == nil)
        #expect(stops["Depot"]?.number == 2)
        #expect(stops["Depot"]?.trips == 202)
        #expect(stops["Terminal"]?.number == 3)
        #expect(stops["Terminal"]?.trips == 7)
    }

    @Test func aThrowingEditWritesBackToTheOriginalReference() {
        final class Station { var arrivals: [Int] = [] }
        enum Failure: Error { case interrupted }
        func edit(_ arrivals: inout [Int]) throws {
            arrivals.append(7)
            throw Failure.interrupted
        }

        var created: [Station] = []
        var stations: [Int: Station] = [:]
        func makeStation(_ key: Int) -> Station {
            let station = Station()
            created.append(station)
            return station
        }
        #expect(throws: Failure.interrupted) {
            try stations.withPropertyMap(for: \.arrivals, default: makeStation) { arrivals in
                try edit(&arrivals[0])
            }
        }
        #expect(created.count == 1)
        #expect(stations[0] === created.first)
        #expect(stations[0]?.arrivals == [7])
    }

    @Test func aCustomMapSuppliesOneRecordForTheEntireEdit() {
        final class Catalog: MutablePropertyMap {
            var reads = 0
            var writes = 0
            var saved: Service?
            subscript(key: String) -> Service {
                get {
                    reads += 1
                    return saved ?? Service(id: "\(key)-\(reads)", hops: reads)
                }
                set {
                    writes += 1
                    saved = newValue
                }
            }
        }

        var catalog = Catalog()
        catalog.withPropertyMap(for: \.hops) { hops in
            hops["store"]? += 2
        }
        #expect(catalog.reads == 1)
        #expect(catalog.writes == 1)
        #expect(catalog.saved?.id == "store-1")
        #expect(catalog.saved?.hops == 3)
    }

    @Test func collectionsThatAlsoConformToMutablePropertyMapKeepTheirFieldCallSite() {
        struct Rows: MutableCollection, MutablePropertyMap {
            typealias Key = Int
            typealias Value = Service
            var services = [Service(id: "gateway")]
            var startIndex: Int { services.startIndex }
            var endIndex: Int { services.endIndex }
            func index(after i: Int) -> Int { services.index(after: i) }
            subscript(i: Int) -> Service {
                get { services[i] }
                set { services[i] = newValue }
            }
        }
        var rows = Rows()
        rows.withPropertyMap(for: \.hops) { $0[0] = 4 }
        #expect(rows[0].hops == 4)
    }

    @Test func callerDefinedRecordMapsAddressFieldsByTheirOwnKeys() {
        struct ID { let slot: Int }
        struct Catalog: MutablePropertyMap {
            var services = [Service(id: "one"), Service(id: "two")]
            subscript(id: ID) -> Service {
                get { services[id.slot] }
                set { services[id.slot] = newValue }
            }
        }
        var catalog = Catalog()
        catalog.withPropertyMap(for: \.team) { teams in
            teams[ID(slot: 1)] = "identity"
        }
        #expect(catalog.services.map(\.team) == [nil, "identity"])
        #expect(catalog.services[1].id == "two")
    }
}
