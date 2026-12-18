import GraphChecks

package typealias Arc = GraphChecks.Arc
package typealias Route = GraphChecks.Route

package struct Input: Codable, Hashable, Sendable {
    package var count: Int
    package var edges: [Arc]
    package var order: [Int]
    package var source: Int?
    package var target: Int?
    package var parameter: Int
    package var sources: [Int]?
    package var goals: [Int]?
    package var heuristic: [Int]?
    package var grid: GridLayout?

    package init(count: Int, edges: [Arc], order: [Int], source: Int?, target: Int?, parameter: Int) {
        self.count = count
        self.edges = edges
        self.order = order
        self.source = source
        self.target = target
        self.parameter = parameter
    }
}

extension Input {
    package var graph: GraphSpec { GraphSpec(vertexCount: count, arcs: edges) }

    package var isWellFormed: Bool {
        guard (0 ... 8).contains(count), edges.count <= 64, (0 ... 32).contains(parameter) else { return false }
        let vertices = 0 ..< count
        guard order.sorted() == Array(vertices),
            [source, target].compactMap({ $0 }).allSatisfy(vertices.contains),
            (sources ?? []).allSatisfy(vertices.contains), (goals ?? []).allSatisfy(vertices.contains),
            edges.allSatisfy({ vertices.contains($0.source) && vertices.contains($0.target) })
        else { return false }
        if let heuristic, heuristic.count != count { return false }
        guard let grid else { return true }
        guard (1 ... 8).contains(grid.width), grid.cells.count == count, Set(grid.cells).count == count,
            grid.cells.allSatisfy({ (0 ..< 64).contains($0) }), Set(edges.map { [$0.source, $0.target] }).count == edges.count
        else { return false }
        return edges.allSatisfy { edge in
            let a = grid.cells[edge.source]
            let b = grid.cells[edge.target]
            return edge.weight >= 1 && abs(a % grid.width - b % grid.width) + abs(a / grid.width - b / grid.width) == 1
        }
    }
}

package struct GridLayout: Codable, Hashable, Sendable {
    package let width: Int
    package let cells: [Int]
    package init(width: Int, cells: [Int]) {
        self.width = width
        self.cells = cells
    }
}

package struct TraversalTrace: Codable {
    package let vertices: [Int]
    package let edges: [Int]

    package init(vertices: [Int], edges: [Int]) {
        self.vertices = vertices
        self.edges = edges
    }
}

package struct DistanceAndPath: Codable, Hashable, Sendable {
    package var distance: Double?
    package var path: Route?

    package init(distance: Double?, path: Route?) {
        self.distance = distance
        self.path = path
    }
}

package struct Topology: Codable, Hashable, Sendable {
    package var cyclic: Bool
    package var order: [Int]

    package init(cyclic: Bool, order: [Int]) {
        self.cyclic = cyclic
        self.order = order
    }
}

package struct Forest: Codable, Hashable, Sendable {
    package var vertices: [Int]
    package var edges: [Int]
    package var weight: Double

    // Incidences 2i and 2i+1 are input edge i in its original and reverse directions.
    package var members: [Int] = []
    package var sources: [Int?] = []
    package var destinations: [Int?] = []
    package var outgoing: [[Int]] = []
    package var incoming: [[Int]] = []
    package var lookup: [[Int?]] = []

    package init(vertices: [Int], edges: [Int], weight: Double) {
        self.vertices = vertices
        self.edges = edges
        self.weight = weight
    }
}

package struct Cut: Codable, Hashable, Sendable {
    package var left: [Int]
    package var right: [Int]
    package var edges: [Int]
    package var members: [Int]
    package var weight: Double

    package init(left: [Int], right: [Int], edges: [Int], members: [Int], weight: Double) {
        self.members = members
        self.left = left
        self.right = right
        self.edges = edges
        self.weight = weight
    }
}

package struct Pairs: Codable, Hashable, Sendable {
    package var size: Int
    package var partners: [Int?]
    package var edges: [Int]

    package var vertices: [Int] = []
    package var members: [Int] = []
    package var outgoing: [[MatchingStep]] = []
    package var incoming: [[MatchingStep]] = []
    package var lookup: [[MatchingStep?]] = []
    package var acceptedAlternatives: [Int] = []

    package init(size: Int, partners: [Int?], edges: [Int]) {
        self.size = size
        self.partners = partners
        self.edges = edges
    }
}

package struct MatchingStep: Codable, Hashable, Sendable {
    package let edge: Int
    package let position: Int
    package let source: Int
    package let destination: Int

    package init(edge: Int, position: Int, source: Int, destination: Int) {
        self.edge = edge
        self.position = position
        self.source = source
        self.destination = destination
    }
}

package struct Flow: Codable, Hashable, Sendable {
    package var value: Int
    package var flows: [Int]
    package var cost: Int?
    package var feasible: Bool?

    package init(value: Int, flows: [Int], cost: Int?, feasible: Bool?) {
        self.value = value
        self.flows = flows
        self.cost = cost
        self.feasible = feasible
    }
}

package struct Communities: Codable, Hashable, Sendable {
    package var groups: [[Int]]
    package var modularity: Double

    package init(groups: [[Int]], modularity: Double) {
        self.groups = groups
        self.modularity = modularity
    }
}

package struct Coloring: Codable, Hashable, Sendable {
    package var colors: [Int?]
    package var count: Int
    package var proper: Bool

    package init(colors: [Int?], count: Int, proper: Bool) {
        self.colors = colors
        self.count = count
        self.proper = proper
    }
}

package struct Embedding: Codable, Hashable, Sendable {
    package var rotation: [[Int]]?
    package var branches: [Int]?
    package var edges: [[Int]]?
    package var kind: String?

    package init(rotation: [[Int]]?, branches: [Int]?, edges: [[Int]]?, kind: String?) {
        self.rotation = rotation
        self.branches = branches
        self.edges = edges
        self.kind = kind
    }
}

package struct Generated: Codable, Hashable, Sendable {
    package var count: Int
    package var edges: [[Int]]

    package init(count: Int, edges: [[Int]]) {
        self.count = count
        self.edges = edges
    }
}
