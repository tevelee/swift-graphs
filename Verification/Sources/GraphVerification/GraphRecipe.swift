import VerificationEngine
import VerificationModel

/// Optional constraints on the operation's usual graph generator.
struct GraphRecipe: Decodable {
    enum Topology: String, Decodable {
        case chain, cycle, dag, diamondWithBypass, disconnected, edgeless, parallelEdges

        var minimumVertices: Int {
            switch self {
                case .edgeless, .dag: 0
                case .chain, .cycle: 1
                case .diamondWithBypass: 4
                case .disconnected, .parallelEdges: 2
            }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case topology, vertices, weights, capacities
        case parameter, k, maxDepth, maxEdgeWeight, maxDestinationRank
    }

    let topology: Topology?
    let vertices: ClosedRange<Int>?
    let weights: ClosedRange<Int>?
    let capacities: ClosedRange<Int>?
    let queryLimit: GraphQueryLimit?

    init() {
        topology = nil
        vertices = nil
        weights = nil
        capacities = nil
        queryLimit = nil
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.graphFields(CodingKeys.self)
        topology = try fields.decodeIfPresent(Topology.self, forKey: .topology)
        vertices = try fields.decodeIfPresent(IntegerInterval.self, forKey: .vertices)?.range
        weights = try fields.decodeIfPresent(IntegerInterval.self, forKey: .weights)?.range
        capacities = try fields.decodeIfPresent(IntegerInterval.self, forKey: .capacities)?.range
        queryLimit = try GraphQueryLimit.decode(from: fields, allowsRange: true)
    }

    func vertexCounts(for profile: GraphInputProfile) -> ClosedRange<Int> {
        vertices ?? (max(profile.minimumVertices, topology?.minimumVertices ?? 0) ... 7)
    }

    func generator(for operation: GraphOperation) throws -> (inout Generator) throws -> Input {
        let profile = operation.profile
        try queryLimit?.validate(for: operation)

        let minimum = max(profile.minimumVertices, topology?.minimumVertices ?? 0)
        if let vertices, vertices.lowerBound < minimum || vertices.upperBound > 8 {
            throw Usage("vertices must be within \(minimum)...8 for this graph")
        }
        if let topology {
            if profile.layout == .grid { throw Usage("omit topology to generate the required grid") }
            if [.edgeless, .ring, .bipartite].contains(profile.layout), topology != .edgeless {
                throw Usage("omit topology to use the operation's layout, or choose edgeless")
            }
            if profile.layout == .uniqueArcs, topology == .parallelEdges {
                throw Usage("parallelEdges requires storage that supports multiple edges between a pair of vertices")
            }
        }
        let hasNoEdges = topology == .edgeless || profile.layout == .edgeless || profile.layout == .ring
        if hasNoEdges, weights != nil || capacities != nil {
            throw Usage("an edgeless input has no weights or capacities to generate")
        }

        let limit = Input.maximumEdgeValue
        if let weights {
            guard weights.lowerBound >= -limit && weights.upperBound <= limit else {
                throw Usage("weights must be within -\(limit)...\(limit)")
            }
            if profile.layout == .grid && weights.lowerBound < 1 { throw Usage("grid weights must be positive") }
            if weights.lowerBound < 0 {
                switch profile.weightDomain {
                    case .nonnegative:
                        throw Usage("weights must be nonnegative")
                    case .finiteSigned where ![.chain, .dag, .diamondWithBypass, .disconnected, .parallelEdges].contains(topology):
                        throw Usage("negative weights require chain, dag, diamondWithBypass, disconnected, or parallelEdges to guarantee finite distances")
                    default:
                        break
                }
            }
        }
        if let capacities {
            guard profile.query == .flow else { throw Usage("capacities require a flow query") }
            guard capacities.lowerBound >= 0 && capacities.upperBound <= limit else {
                throw Usage("capacities must be within 0...\(limit)")
            }
        }
        return { $0.graph(profile, recipe: self) }
    }
}
