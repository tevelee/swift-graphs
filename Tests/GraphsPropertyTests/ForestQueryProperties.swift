import GraphChecks
import Graphs
import PropertyBased
import Testing

/// Compare a cut search tree and its rebuilt index with parent walks over the input.
@Suite(.replaySeed)
struct ForestQueryProperties {
    @Test func cuttingTreeEdgesRestartsEachComponentAtItsNewRoot() async {
        let links = zip(Gen.int(in: 0 ... 10), Gen.int(in: -5 ... 5), Gen.int(in: 0 ... 3)).array(of: 0 ... 10)
        await propertyCheck(count: iterations, input: Replay.probe, links) { _, input in
            checkLinks(input)
        }
    }

    // Minimized witnesses for linking separate roots and counting a shared prefix twice.
    @Test func aSingleLinkCanBeCutOrRetained() {
        checkLinks([(0, 0, 0)])
        checkLinks([(0, 1, 1)])
    }

    private func checkLinks(_ input: [(Int, Int, Int)]) {
        var parents: [Int: Int] = [:]
        var costs: [Int: Int] = [:]
        var arcs: [Arc] = []
        for (offset, link) in input.enumerated() {
            let child = offset + 1
            let parent = link.0 % child
            arcs.append(Arc(source: parent, target: child, weight: link.1))
            // BFS must keep the original edge, even when a parallel one costs less.
            arcs.append(Arc(source: parent, target: child, weight: link.1 - 1))
            if link.2 > 0 {
                parents[child] = parent
                costs[child] = link.1
            }
        }
        check(parents: parents, costs: costs, spec: GraphSpec(vertexCount: input.count + 1, arcs: arcs))
    }

    private func check(parents: [Int: Int], costs: [Int: Int], spec: GraphSpec) {
        let built = Built(spec)
        let context = Comment(rawValue: "\(spec.listing), parents \(parents), seed \(Replay.currentSeed ?? "unknown")")
        guard let tree = built.graph.searchTree(from: built.vertices[0], using: .bfs()) else {
            Issue.record("Missing BFS tree, \(context.rawValue)")
            return
        }
        let cut = tree.filterEdges { parents[spec.arcs[built.id($0)].target] != nil }
        guard let rebuilt = cut.rootedForest() else {
            Issue.record("Rejected a forest, \(context.rawValue)")
            return
        }

        let paths = spec.vertices.map { vertex in
            Array(sequence(first: vertex) { parents[$0] })
        }
        let roots = spec.vertices.filter { parents[$0] == nil }
        #expect(cut.treeCount == roots.count, context)
        #expect(Set(cut.roots().map(built.id)) == Set(roots), context)
        #expect(rebuilt.trees.map(\.root) == Array(cut.roots()), context)
        let heights = cut.heights()
        let totals = cut.distanceSums()
        #expect(heights == rebuilt.heights(), context)
        #expect(totals == rebuilt.distanceSums(), context)
        var reads: [Int] = []
        let weights = built.graph.edgeMap { edge in
            let id = built.id(edge)
            reads.append(id)
            return spec.arcs[id].weight
        }
        let sums = cut.pathSumIndex(using: weights)
        // Each edge fits in a byte, while root totals and path sums can overflow.
        let small = cut.pathSumIndex(using: built.graph.edgeMap { Int8(spec.arcs[built.id($0)].weight * 20) })
        let index = rebuilt.ancestorIndex()
        for a in spec.vertices {
            let u = built.vertices[a]
            let chain = paths[a]
            let component = rebuilt.tree(containing: u)
            #expect(component?.path(to: u)?.vertices.map(built.id) == Array(chain.reversed()), context)
            #expect(Array(cut.ancestors(of: u)).map(built.id) == Array(chain.dropFirst()), context)
            let descendants = spec.vertices.filter { paths[$0].contains(a) }
            #expect(heights[u] == descendants.map { paths[$0].count - chain.count }.max(), context)
            #expect(component?.subtree(rootedAt: u).map { Set($0.vertices().map(built.id)) } == Set(descendants), context)
            var total = 0
            for b in spec.vertices {
                let v = built.vertices[b]
                let other = paths[b]
                let common = chain.first { other.contains($0) }
                #expect(index.lowestCommonAncestor(of: u, and: v).map(built.id) == common, context)
                guard let common else {
                    #expect(index.distance(from: u, to: v) == nil, context)
                    #expect(sums.sum(from: u, to: v) == nil, context)
                    #expect(small.sum(from: u, to: v) == nil, context)
                    continue
                }
                let up = chain.prefix { $0 != common }
                let down = other.prefix { $0 != common }.reversed()
                let route = Array(up) + [common] + down
                let cost = (Array(up) + down).reduce(0) { $0 + costs[$1]! }
                total += route.count - 1
                #expect(index.distance(from: u, to: v) == route.count - 1, context)
                #expect(sums.sum(from: u, to: v) == cost, context)
                #expect(small.sum(from: u, to: v) == Int8(exactly: cost * 20), context)
                let actual = route.indices.compactMap { index.vertex(at: $0, from: u, to: v) }.map(built.id)
                #expect(actual == route, context)
            }
            #expect(totals[u] == total, context)
        }
        #expect(reads.sorted() == parents.keys.map { 2 * ($0 - 1) }.sorted(), context)
    }
}
