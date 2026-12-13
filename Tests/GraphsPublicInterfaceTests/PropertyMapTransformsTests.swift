import Graphs
import Testing

@Test func derivesAndRecordsValuesOnDemand() {
    struct Stop { let id: Int }
    let base = DictionaryPropertyMap([1: 4], defaultValue: 3)
    var reads: [Int] = []
    let prices = base.observingReads { key, _ in reads.append(key) }
        .mapValues { $0 * 2 }.combining(base, +)
    let stops = prices.pullback(\Stop.id)
    #expect(reads.isEmpty)
    #expect(stops[Stop(id: 1)] == 12)
    let saved = prices.materialized(for: [2, 2, 1])
    #expect(saved == [2: 9, 1: 12])
    #expect(reads == [1, 2, 1])
}
