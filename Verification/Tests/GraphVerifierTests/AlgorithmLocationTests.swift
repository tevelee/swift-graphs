import Foundation
import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

struct AlgorithmLocationTests {
    @Test(arguments: [
        ("path/astarAdmissible", "path costs differ", "AStar"),
        ("path/astarUntilAny", "path costs differ", "AStar"),
        ("path/bidirectional", "wrong vertex endpoints", "BidirectionalPath"),
        ("path/bidirectional", "path vertex/edge counts disagree", "BidirectionalPath"),
        ("path/bidirectional", "edge does not join consecutive vertices", "BidirectionalPath"),
        ("path/hierarchy", "incorrect distance", "ContractionHierarchyQuery"),
        ("path/hierarchy", "path costs differ", "ContractionHierarchyPreprocessing"),
        ("path/savedBellmanFord", "saved path accepted a different source", "SingleSourceShortestPath"),
        ("path/savedSPFA", "saved path accepted a different source", "SingleSourceShortestPath"),
        ("components/dfsDirected", "incorrect component partition", "DFSConnectedComponents"),
        ("properties/bipartite", "incorrect bipartite decision", "DFSBipartitePropertyAlgorithm"),
        ("properties/bipartiteBFSDirected", "incorrect bipartiteBFSDirected decision", "BFSBipartitePropertyAlgorithm"),
        ("properties/bipartiteDFSDirected", "incorrect bipartiteDFSDirected decision", "DFSBipartitePropertyAlgorithm"),
        ("ordering/smallestLast", "did not remove a minimum-degree vertex", "SmallestLastVertexOrdering"),
        ("topology/dfs", "edge violates topological order", "DFSTopologicalSort"),
        ("topology/kahn", "edge violates topological order", "Kahn"),
        ("topology/dfs", "wrong reconstructed generations", "TopologicalGenerations"),
        ("topology/priority", "wrong ready order", "Kahn"),
        ("color/greedy", "improper coloring", "Coloring+Greedy"),
        ("color/dsatur", "improper coloring", "DSaturColoring"),
        ("color/welshPowell", "improper coloring", "WelshPowellColoring"),
        ("communities/louvain", "reported modularity differs from the partition", "LouvainCommunityDetection"),
    ])
    func failureIdentifiesTheImplementation(id: String, rule: String, implementation: String) throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let input = Input(count: 2, edges: [], order: [0, 1], source: 0, target: 1, parameter: 1)
        let operation = try #require(GraphOperation.named(id))
        let issue = VerificationEngine.Issue(rule: rule, expected: .array([]), actual: .array([]))
        let report = graphPresentation(operation, input, issue, root: root)
        let location = try #require(report.inspect)
        #expect(location.file.hasSuffix("/\(implementation).swift"))
        #expect(location.line > 0)
    }
}
