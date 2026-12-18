import Graphs
import VerificationModel

extension WalkQueries {
    func eulerian() -> EulerianReport {
        EulerianReport(
            hasPath: query("path") { $0.hasEulerianPath() },
            hasCycle: query("cycle") { $0.hasEulerianCycle() },
            bfsPath: query("BFS path") { $0.hasEulerianPath(using: .bfs()) },
            bfsCycle: query("BFS cycle") { $0.hasEulerianCycle(using: .bfs()) },
            dfsPath: query("DFS path") { $0.hasEulerianPath(using: .dfs()) },
            dfsCycle: query("DFS cycle") { $0.hasEulerianCycle(using: .dfs()) },
            path: query("Hierholzer path") { $0.eulerianPath() }.map(route),
            cycle: query("Hierholzer cycle") { $0.eulerianCycle() }.map(route),
            rereads: rereads
        )
    }
}
