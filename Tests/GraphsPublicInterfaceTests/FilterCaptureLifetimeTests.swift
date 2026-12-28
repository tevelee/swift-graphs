import Graphs
import Testing

struct FilterCaptureLifetimeTests {
    private final class Schedule {
        let closed = "Park"
        var checks = 0

        func isOpen(_ stop: String) -> Bool {
            checks += 1
            return stop != closed
        }
    }

    @Test func aSnapshotLeavesTheFilterAndItsCapturesBehind() async {
        weak var owner: Schedule?

        func makeView() -> MemoizedGraph<FilteredGraphView<InlineGraph<String, SimpleEdge<String>>>> {
            let routes = InlineGraph(edges: [("Depot", "Park"), ("Depot", "School")])
            let schedule = Schedule()
            owner = schedule
            return routes.filterVertices(where: schedule.isOpen).memoized()
        }

        func prepare() -> IncidenceSnapshot<String, SimpleEdge<String>> {
            let view = makeView()
            #expect(Array(view.successors(of: "Depot")) == ["School"])
            let checks = owner?.checks
            view.invalidate()
            #expect(owner != nil)
            let snapshot = view.snapshot()
            #expect((owner?.checks ?? 0) > (checks ?? 0))
            return snapshot
        }

        let snapshot = prepare()
        #expect(owner == nil)
        let stops = await Task.detached { Array(snapshot.successors(of: "Depot")) }.value
        #expect(stops == ["School"])
        #expect(!snapshot.contains(vertex: "Park"))
    }

    @Test func aSnapshotKeepsReferenceDescriptors() {
        final class Stop: Hashable {
            var name = "Park"
            static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        weak var station: Stop?
        func prepare() -> IncidenceSnapshot<Stop, SimpleEdge<Stop>> {
            let park = Stop()
            station = park
            return InlineGraph(edges: [(park, park)]).snapshot()
        }

        let snapshot = prepare()
        station?.name = "Gardens"
        #expect(snapshot.vertices().first { $0 === station }?.name == "Gardens")
    }
}
