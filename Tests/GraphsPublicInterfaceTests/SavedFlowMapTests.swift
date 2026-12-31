import Graphs
import Testing

struct SavedFlowMapTests {
    @Test func bothMapsReadFlowAndUseZeroForMissingEdges() {
        let maximum = MaximumFlowResult(
            flowValue: 3,
            edgeFlows: ["in": 3, "out": 3],
            residualCapacities: ["in": 7, "out": 0],
            cutEdges: ["out"],
            sourceSideVertices: [0, 1],
            sinkSideVertices: [2]
        )
        let priced = MinimumCostFlowResult<Int, String, Int>(
            flowValue: 3,
            totalCost: 12,
            edgeFlows: maximum.edgeFlows,
            isFeasible: false
        )
        let edges = ["out", "missing", "in", "out"]
        #expect(edges.map(maximum) == [3, 0, 3, 3])
        #expect(edges.grouped(by: priced) == [3: ["out", "in", "out"], 0: ["missing"]])
        #expect(maximum["in"] == maximum.flow(through: "in"))
        #expect(priced["missing"] == priced.flow(through: "missing"))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func onlyOneReservedUnitCanLeaveTheMoreExpensiveHub() {
            let graph = WeightedGraph<Int, Int> {
                (0, 1, 1)
                (1, 3, 1)
                (0, 2, 4)
                (2, 3, 4)
            }
            let reserved = graph.flow(from: 0, to: 3).minimumCost(capacity: .uniform(2), unitCost: .value, demand: 3)
            let shipment = graph.flow(from: 2, to: 3).maximum(capacity: .map(reserved))
            #expect(shipment.flowValue == 1)
            #expect(graph.outgoingEdges(of: 2).sum(of: shipment) == 1)
        }

        @Test func repeatedOccurrencesReadTheSameDescriptorTotal() {
            let graph = InlineGraph(edges: [(0, 1), (0, 1)])
            let maximum = graph.flow(from: 0, to: 1).maximum(capacity: .uniform(2))
            let priced = graph.flow(from: 0, to: 1).minimumCost(capacity: .uniform(2), unitCost: .uniform(3), demand: 3)
            #expect(graph.edges().map(maximum) == [4, 4])
            #expect(graph.edges().map(priced) == [3, 3])
        }

        @Test func undirectedAssignmentsKeepTheDirectionThatCarriedFlow() throws {
            let roads = InlineGraph(edges: [(1, 0)]).indexingIncomingEdges().undirected()
            let forward = try #require(roads.outgoingEdges(of: 0).first { _ in true })
            let backward = try #require(roads.outgoingEdges(of: 1).first { _ in true })
            let maximum = roads.flow(from: 0, to: 1).maximum(capacity: .uniform(4))
            let priced = roads.flow(from: 0, to: 1).minimumCost(capacity: .uniform(4), unitCost: .uniform(2), demand: 5)
            #expect(!priced.isFeasible)
            #expect([forward, backward].map(maximum) == [4, 0])
            #expect([forward, backward].map(priced) == [4, 0])
        }
    #endif
}
