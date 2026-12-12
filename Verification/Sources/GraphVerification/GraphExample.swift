import VerificationEngine
import VerificationModel

/// A graph as written by a case author. Vertex and edge array order define the worker's IDs.
struct GraphExample: Decodable {
    private struct Edge: Decodable {
        let from, to: String
        let weight, capacity: Int

        init(from: String, to: String, weight: Int, capacity: Int = 1) {
            self.from = from
            self.to = to
            self.weight = weight
            self.capacity = capacity
        }

        enum CodingKeys: String, CodingKey { case from, to, weight, capacity }
        init(from decoder: Decoder) throws {
            let fields = try decoder.graphFields(CodingKeys.self)
            from = try fields.decode(String.self, forKey: .from)
            to = try fields.decode(String.self, forKey: .to)
            weight = try fields.decodeIfPresent(Int.self, forKey: .weight) ?? 1
            capacity = try fields.decodeIfPresent(Int.self, forKey: .capacity) ?? 1
        }
    }

    private struct Neighbor: Decodable {
        let to: String
        let weight, capacity: Int

        enum CodingKeys: String, CodingKey { case to, weight, capacity }
        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer()
            do {
                to = try value.decode(String.self)
                weight = 1
                capacity = 1
            } catch DecodingError.typeMismatch {
                let fields = try decoder.graphFields(CodingKeys.self)
                to = try fields.decode(String.self, forKey: .to)
                weight = try fields.decodeIfPresent(Int.self, forKey: .weight) ?? 1
                capacity = try fields.decodeIfPresent(Int.self, forKey: .capacity) ?? 1
            }
        }
    }

    private struct Grid: Decodable {
        let width: Int
        let cells: [String: Int]

        enum CodingKeys: String, CodingKey { case width, cells }
        init(from decoder: Decoder) throws {
            let fields = try decoder.graphFields(CodingKeys.self)
            width = try fields.decode(Int.self, forKey: .width)
            cells = try fields.decode([String: Int].self, forKey: .cells)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case vertices, edges, adjacencyList, weightMatrix, from, to, sources, goals, rankOrder, heuristic, grid
        case parameter, k, maxDepth, maxEdgeWeight, maxDestinationRank
    }

    private let vertices: [String]
    private let edges: [Edge]
    private let from, to: String?
    private let sources, goals, rankOrder: [String]?
    private let heuristic: [String: Int]?
    private let grid: Grid?
    private let limit: GraphQueryLimit?

    init(from decoder: Decoder) throws {
        let fields = try decoder.graphFields(CodingKeys.self)
        vertices = try fields.decode([String].self, forKey: .vertices)
        edges = try Self.decodeEdges(in: fields, vertices: vertices)
        from = try fields.decodeIfPresent(String.self, forKey: .from)
        to = try fields.decodeIfPresent(String.self, forKey: .to)
        sources = try fields.decodeIfPresent([String].self, forKey: .sources)
        goals = try fields.decodeIfPresent([String].self, forKey: .goals)
        rankOrder = try fields.decodeIfPresent([String].self, forKey: .rankOrder)
        heuristic = try fields.decodeIfPresent([String: Int].self, forKey: .heuristic)
        grid = try fields.decodeIfPresent(Grid.self, forKey: .grid)
        limit = try GraphQueryLimit.decode(from: fields, allowsRange: false)
    }

    private static func decodeEdges(in fields: KeyedDecodingContainer<CodingKeys>, vertices: [String]) throws -> [Edge] {
        let representations: [CodingKeys] = [.edges, .adjacencyList, .weightMatrix]
        guard representations.filter(fields.contains).count <= 1 else {
            throw Usage("choose one of edges, adjacencyList or weightMatrix")
        }
        if fields.contains(.adjacencyList) {
            let rows = try fields.decode([String: [Neighbor]].self, forKey: .adjacencyList)
            if let unknown = Set(rows.keys).subtracting(vertices).sorted().first {
                throw Usage("adjacencyList row '\(unknown)' is missing from vertices")
            }
            return vertices.flatMap { source in
                (rows[source] ?? []).map { Edge(from: source, to: $0.to, weight: $0.weight, capacity: $0.capacity) }
            }
        }
        if fields.contains(.weightMatrix) {
            let rows = try fields.decode([[Int?]].self, forKey: .weightMatrix)
            guard rows.count == vertices.count, rows.allSatisfy({ $0.count == vertices.count }) else {
                throw Usage("weightMatrix must have one row and one column per declared vertex")
            }
            return rows.enumerated().flatMap { row, values in
                values.enumerated().compactMap { column, weight in
                    weight.map { Edge(from: vertices[row], to: vertices[column], weight: $0) }
                }
            }
        }
        return try fields.decodeIfPresent([Edge].self, forKey: .edges) ?? []
    }

    func materialize(for operation: GraphOperation) throws -> Input {
        try limit?.validate(for: operation)
        if sources != nil, operation.profile.query != .multiSource {
            throw Usage("\(operation.id) does not take a sources list")
        }
        if goals != nil, operation.profile.query != .multiGoal {
            throw Usage("\(operation.id) does not take a goals list")
        }
        if operation.profile.query == .multiSource, from != nil || to != nil {
            throw Usage("\(operation.id) takes its starting vertices from sources")
        }
        if operation.profile.query == .multiGoal, to != nil {
            throw Usage("\(operation.id) takes its destination vertices from goals")
        }
        if heuristic != nil, operation.profile.heuristic == .none {
            throw Usage("\(operation.id) does not use a supplied heuristic")
        }
        if grid != nil, operation.profile.layout != .grid {
            throw Usage("\(operation.id) does not use a grid")
        }
        var ids: [String: Int] = [:]
        for (index, vertex) in vertices.enumerated() {
            guard ids.updateValue(index, forKey: vertex) == nil else { throw Usage("duplicate vertex '\(vertex)'") }
        }
        func id(_ name: String) throws -> Int {
            guard let index = ids[name] else { throw Usage("vertex '\(name)' is missing from vertices") }
            return index
        }

        let arcs = try edges.map { edge in
            try Arc(source: id(edge.from), target: id(edge.to), weight: edge.weight, capacity: edge.capacity)
        }
        var ranks = Array(vertices.indices)
        if let rankOrder {
            guard rankOrder.count == vertices.count, Set(rankOrder) == Set(vertices) else {
                throw Usage("rankOrder must list every vertex exactly once, in increasing rank")
            }
            for (rank, name) in rankOrder.enumerated() { ranks[try id(name)] = rank }
        }

        var input = try Input(
            count: vertices.count,
            edges: arcs,
            order: ranks,
            source: from.map(id),
            target: to.map(id),
            parameter: limit?.range.lowerBound ?? 0
        )
        input.sources = try sources?.map(id)
        input.goals = try goals?.map(id)
        if let heuristic {
            var estimates = Array(repeating: 0, count: vertices.count)
            for (name, value) in heuristic { estimates[try id(name)] = value }
            input.heuristic = estimates
        } else if operation.profile.heuristic != .none {
            input.heuristic = Array(repeating: 0, count: vertices.count)
        }
        if let grid {
            guard Set(grid.cells.keys) == Set(vertices) else { throw Usage("grid.cells must give a row-major cell ID for every declared vertex") }
            input.grid = GridLayout(width: grid.width, cells: vertices.compactMap { grid.cells[$0] })
        }

        // Some all-pairs and single-source worker APIs still carry two wire endpoints.
        if operation.profile.query == .allPairs { input.source = input.source ?? vertices.indices.first }
        if input.target == nil {
            if operation.profile.query == .multiGoal { input.target = input.goals?.first ?? input.source }
            if operation.profile.query == .allPairs || operation.profile.query == .singleSource { input.target = input.source }
        }

        try input.validate(for: operation)
        try validateEdgeValues(in: input, for: operation)
        if operation.profile.layout == .uniqueArcs, Set(arcs.map { [$0.source, $0.target] }).count != arcs.count {
            throw Usage("\(operation.id) requires at most one edge for each ordered pair of vertices")
        }
        return input
    }

    private func validateEdgeValues(in input: Input, for operation: GraphOperation) throws {
        let limit = Input.maximumEdgeValue
        guard edges.allSatisfy({ (-limit ... limit).contains($0.weight) && (0 ... limit).contains($0.capacity) }) else {
            throw Usage("weights must be within -\(limit)...\(limit) and capacities within 0...\(limit)")
        }
        guard edges.contains(where: { $0.weight < 0 }) else { return }
        switch operation.profile.weightDomain {
            case .signed: break
            case .nonnegative: throw Usage("\(operation.id) requires nonnegative edge weights")
            case .finiteSigned:
                // Single-source distances only need finite optima in the reachable component.
                let query = operation.profile.query
                let starts = query == .endpoints || query == .singleSource ? [input.source!] : Array(input.vertices)
                if starts.contains(where: { input.distances(from: $0, arcs: input.edges).negativeCycle }) {
                    throw Usage("\(operation.id) requires finite optima and the graph contains a negative-weight cycle")
                }
        }
    }
}
