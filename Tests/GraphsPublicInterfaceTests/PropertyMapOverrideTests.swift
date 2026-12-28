import Graphs
import Testing

struct PropertyMapOverrideTests {
    @Test func dictionaryOverridesDistinguishMissingEntriesFromExplicitNil() {
        final class Teams: PropertyMap {
            var reads: [String] = []
            subscript(service: String) -> String? {
                reads.append(service)
                return "ops"
            }
        }
        let base = Teams()
        let scenario = base.overriding(["monitor": nil, "queue": "platform"])
        #expect(scenario["monitor"] == nil)
        #expect(scenario["queue"] == "platform")
        #expect(base.reads.isEmpty)
        #expect(scenario["gateway"] == "ops")
        #expect(base.reads == ["gateway"])
    }

    @Test func dictionaryAndMapOverridesCanShareTheSameSnapshotAcrossTasks() async {
        func read(_ map: some PropertyMap<Int, String?> & Sendable) async -> [String?] {
            await Task.detached { [0, 1, 2].map(map) }.value
        }
        let teams = DictionaryPropertyMap<Int, String?>(defaultValue: "ops")
        var changes: [Int: String?] = [1: nil, 2: "platform"]
        let direct = teams.overriding(changes)
        let projected = teams.overriding(changes.propertyMap)
        changes[2] = "support"

        let expected: [String?] = ["ops", nil, "platform"]
        #expect(await read(direct) == expected)
        #expect(await read(projected) == expected)
        #expect(await read(teams.overriding(changes)) == ["ops", nil, "support"])
    }

    @Test func callersCanSupplyBothMapsWithNonHashableKeys() {
        struct Site { let id: Int }
        struct Ratings: PropertyMap {
            subscript(site: Site) -> Int { 10 + site.id }
        }
        struct Maintenance: PropertyMap {
            subscript(site: Site) -> Int? { site.id == 1 ? 0 : nil }
        }
        let base = Ratings()
        let scenario = base.overriding(Maintenance())
        #expect(scenario[Site(id: 1)] == 0)
        #expect(scenario[Site(id: 2)] == 12)
        #expect(base[Site(id: 1)] == 11)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func flowReadsScenarioCapacityFromTheView() throws {
            var network = AdjacencyList()
            let source = network.addVertex()
            let sink = network.addVertex()
            let edge = network.addEdge(from: source, to: sink)
            let feeder = try #require(edge)
            let rated = DictionaryPropertyMap<AdjacencyList.EdgeDescriptor, Int>(defaultValue: 10)
            let limited = rated.overriding([feeder: 3])
            #expect(network.flow(from: source, to: sink).maximum(capacity: .map(limited)).flowValue == 3)
            #expect(network.flow(from: source, to: sink).maximum(capacity: .map(rated)).flowValue == 10)
        }
    #endif
}
