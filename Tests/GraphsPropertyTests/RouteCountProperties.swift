import Graphs
import PropertyBased
import Testing

@Suite(.replaySeed)
struct RouteCountProperties {
    @Test func singlePassCountsMatchProductsOfParallelChoices() async {
        let layers = Gen.int(in: 0 ... 6).array(of: 2 ... 9)
        await propertyCheck(count: iterations, input: layers, Gen.int(in: 0 ... 2)) { choices, shortcuts in
            let target = choices.count
            let throughLayers = choices.reduce(1, *)
            let minimumHop = shortcuts == 0 ? throughLayers : shortcuts
            func input() -> LazyIncidenceGraph<Int, SimpleEdge<Int>, [SimpleEdge<Int>]> {
                var opened: Set<Int> = []
                return LazyIncidenceGraph(edges: { vertex in
                    guard opened.insert(vertex).inserted else {
                        Issue.record("Opened a single-pass row twice")
                        return []
                    }
                    guard vertex < target else { return [] }
                    let step = SimpleEdge(source: vertex, destination: vertex + 1)
                    let direct = SimpleEdge(source: vertex, destination: target)
                    return Array(repeating: step, count: choices[vertex]) + Array(repeating: direct, count: vertex == 0 ? shortcuts : 0)
                })
            }
            #expect(input().shortestPathCount(from: 0, to: target, as: UInt8.self) == UInt8(exactly: minimumHop))
            #expect(input().shortestPathCount(from: 0, to: target) == minimumHop)
            #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
                let total = throughLayers + shortcuts
                #expect(input().pathCount(from: 0, to: target, as: Int8.self) == Int8(exactly: total))
                #expect(input().pathCount(from: 0, to: target) == total)
            #endif
        }
    }
}
