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
            #expect(network.maximumFlow(from: source, to: sink, capacity: .map(limited)).flowValue == 3)
            #expect(network.maximumFlow(from: source, to: sink, capacity: .map(rated)).flowValue == 10)
        }
    #endif
}
