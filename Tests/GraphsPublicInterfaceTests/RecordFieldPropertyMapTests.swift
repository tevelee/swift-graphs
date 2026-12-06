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

    @Test func throwingBodyWritesBackANewReferenceRecord() {
        final class Record { var count = 0 }
        enum Failure: Error { case interrupted }
        let makeRecord: (Int) -> Record = { _ in Record() }
        var records: [Int: Record] = [:]
        #expect(throws: Failure.interrupted) {
            try records.withPropertyMap(for: \.count, default: makeRecord) { counts in
                counts[4] += 1
                throw Failure.interrupted
            }
        }
        #expect(records[4]?.count == 1)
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
