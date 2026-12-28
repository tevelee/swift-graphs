import Graphs
import VerificationEngine
import VerificationModel

extension WalkQueries {
    func eulerian() -> EulerianReport {
        EulerianReport(
            hasPath: query("path") { $0.eulerian.hasPath() },
            hasCycle: query("cycle") { $0.eulerian.hasCycle() },
            bfsPath: query("BFS path") { $0.eulerian.hasPath(using: .bfs()) },
            bfsCycle: query("BFS cycle") { $0.eulerian.hasCycle(using: .bfs()) },
            dfsPath: query("DFS path") { $0.eulerian.hasPath(using: .dfs()) },
            dfsCycle: query("DFS cycle") { $0.eulerian.hasCycle(using: .dfs()) },
            path: query("Hierholzer path") { $0.eulerian.path() }.map(route),
            cycle: query("Hierholzer cycle") { $0.eulerian.cycle() }.map(route),
            rereads: rereads
        )
    }
}

/// The edge list can answer symmetry queries without opening either incidence row.
struct ListedRows: VertexListGraph, EdgeListGraph, BidirectionalGraph {
    let rows: SinglePassInput
    let ids: Range<Int>

    func vertices() -> [Int] { rows.vertices() }
    func edges() -> Range<Int> { ids }
    func outgoingEdges(of vertex: Int) -> [Int] { rows.outgoingEdges(of: vertex) }
    func incomingEdges(of vertex: Int) -> [Int] { rows.incomingEdges(of: vertex) }
    func source(of edge: Int) -> Int? { rows.source(of: edge) }
    func destination(of edge: Int) -> Int? { rows.destination(of: edge) }

    static var worker: WorkerOperation {
        WorkerOperation("euler/split") { (input: Input) in
            guard input.isWellFormed else { throw ProbeError.invalidInput }
            // Keep one orientation per input arc, then restore undirected incidence.
            // Both restored directions must remain available from the same raw rows.
            let queries = WalkQueries(
                input,
                view: { rows in
                    ListedRows(rows: rows, ids: input.edges.indices).undirected().filterEdges { !$0.flipped }.undirected()
                },
                id: { $0.base.base + ($0.flipped ? input.edges.count : 0) }
            )
            return queries.eulerian()
        }
    }
}
