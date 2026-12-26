#if canImport(SwiftUI)
    import SwiftUI

    extension GraphDiagramLayout {
        /// Arranges each group independently, then positions its measured bounds as one vertex.
        ///
        /// The outer layout receives group keys in first appearance order and the
        /// connections between groups. Each inner layout receives just its members
        /// and internal connections. The diagram retains the original vertices and edges.
        /// Supply another clustered layout for an inner group to nest subsystems.
        ///
        ///     let layout = GraphDiagramLayout<String>.clustered(by: team) { department in
        ///         department == "Design" ? .circular() : .layered(axis: .vertical)
        ///     }
        ///
        /// Configure each layout's spacing separately. The measured bounds include
        /// vertex frames. Leave room for annotations or cluster backgrounds in the outer gaps.
        public static func clustered<Group: Hashable>(
            by group: @escaping (Vertex) -> Group,
            outer: GraphDiagramLayout<Group> = .layered(spacing: 88, siblingSpacing: 48),
            layout: @escaping (Group) -> Self = { _ in .automatic }
        ) -> Self {
            Self { vertices, edges, directed, options in
                let order = options.ordered(Array(vertices.indices), in: vertices)
                var indices: [Group: Int] = [:]
                var keys: [Group] = []
                var members: [[Int]] = []
                var groups = Array(repeating: 0, count: vertices.count)
                var slots = groups
                for index in order {
                    let key = group(vertices[index])
                    let id = indices[key] ?? keys.count
                    if id == keys.count {
                        indices[key] = id
                        keys.append(key)
                        members.append([])
                    }
                    groups[index] = id
                    slots[index] = members[id].count
                    members[id].append(index)
                }

                // The last bucket holds connections between groups. Retain the
                // original edge indices to put each routing decision back in order.
                let outside = keys.count
                var buckets = Array(repeating: [Int](), count: outside + 1)
                for (index, edge) in edges.enumerated() {
                    let source = groups[edge.source]
                    let destination = groups[edge.destination]
                    buckets[source == destination ? source : outside].append(index)
                }
                var routes = edges
                func prepare<Key>(_ layout: GraphDiagramLayout<Key>, _ labels: [Key], _ bucket: Int, using map: [Int]) -> GraphDiagramPlacement {
                    let connections = buckets[bucket].map { index in
                        let edge = edges[index]
                        return GraphDiagramConnection(
                            source: map[edge.source],
                            destination: map[edge.destination],
                            lane: edge.lane,
                            parallelIndex: edge.parallelIndex,
                            parallelCount: edge.parallelCount
                        )
                    }
                    let placement = layout.prepare(labels, connections, directed)
                    for (index, route) in zip(buckets[bucket], placement.routes) {
                        routes[index].bypass = route.bypass
                    }
                    return placement
                }
                let inner = keys.indices.map { id in
                    prepare(layout(keys[id]), members[id].map { vertices[$0] }, id, using: slots)
                }
                let parent = prepare(outer, keys, outside, using: groups)
                var result = GraphDiagramPlacement(routes: routes, axis: parent.axis) { [members, groups] sizes in
                    var centers = Array(repeating: CGPoint.zero, count: sizes.count)
                    let bounds = inner.indices.map { id in
                        let frames = inner[id].frames(sizes: members[id].map { sizes[$0] })
                        var bounds = CGRect.null
                        for (index, frame) in zip(members[id], frames) {
                            centers[index] = CGPoint(x: frame.midX, y: frame.midY)
                            bounds = bounds.union(frame)
                        }
                        return bounds
                    }
                    let targets = parent.positions(bounds.map(\.size))
                    return centers.indices.map { index in
                        let id = groups[index]
                        return CGPoint(
                            x: centers[index].x - bounds[id].midX + targets[id].x,
                            y: centers[index].y - bounds[id].midY + targets[id].y
                        )
                    }
                }
                result.routing = parent.routing
                return result
            }
        }
    }
#endif
