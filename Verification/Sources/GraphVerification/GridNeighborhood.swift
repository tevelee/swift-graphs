import VerificationEngine
import VerificationModel

extension GridQuery {
    static func generate(_ rng: inout Generator) -> Self {
        let width = rng.draw(0 ... 5)
        let height = rng.draw(0 ... 5)
        return Self(
            width: width,
            height: height,
            directions: Movement.allCases.filter { _ in rng.draw(0 ... 1) == 1 },
            cell: Cell(rng.draw(-1 ... width), rng.draw(-1 ... height))
        )
    }

    var features: Set<String> {
        var labels: Set<String> = []
        if width == 0 || height == 0 { labels.insert("empty grid") }
        if width == 1 || height == 1 { labels.insert("single row or column") }
        let outsideX = !(0 ..< width).contains(cell.x)
        let outsideY = !(0 ..< height).contains(cell.y)
        if outsideX && outsideY {
            labels.insert("outside corner")
        } else if outsideX || outsideY {
            labels.insert("outside side")
        } else {
            labels.insert("in bounds")
        }
        if directions.isEmpty { labels.insert("no movements") }
        if directions.count == 1 { labels.insert("one movement") }
        if directions.contains(where: { [.upRight, .downRight, .downLeft, .upLeft].contains($0) }) { labels.insert("diagonal") }
        return labels
    }

    func validate() throws {
        guard (0 ... 8).contains(width), (0 ... 8).contains(height), (-1 ... width).contains(cell.x),
            (-1 ... height).contains(cell.y), Set(directions).count == directions.count
        else {
            throw Usage("expected a grid up to 8 by 8, distinct directions, and a query inside or one cell outside")
        }
    }

    var smaller: [Self] {
        var candidates: [Self] = []
        if width > max(0, cell.x) {
            var q = self
            q.width -= 1
            candidates.append(q)
        }
        if height > max(0, cell.y) {
            var q = self
            q.height -= 1
            candidates.append(q)
        }
        if cell.x != 0 {
            var q = self
            q.cell = Cell(cell.x - cell.x.signum(), cell.y)
            candidates.append(q)
        }
        if cell.y != 0 {
            var q = self
            q.cell = Cell(cell.x, cell.y - cell.y.signum())
            candidates.append(q)
        }
        for index in directions.indices {
            var q = self
            q.directions.remove(at: index)
            candidates.append(q)
        }
        return candidates
    }
}

extension NeighborhoodQuery {
    /// Enumerate real cells whose displacement from the query is an allowed move.
    package func expected(_ query: GridQuery) -> Neighborhood {
        let offsets: [Movement: (Int, Int)] = [
            .up: (0, -1), .right: (1, 0), .down: (0, 1), .left: (-1, 0),
            .upRight: (1, -1), .downRight: (1, 1), .downLeft: (-1, 1), .upLeft: (-1, -1),
        ]
        guard (0 ..< query.width).contains(query.cell.x), (0 ..< query.height).contains(query.cell.y) else {
            return Neighborhood([], degree: 0)
        }
        let sign = self == .incoming ? -1 : 1
        let neighbors = query.directions.compactMap { direction -> Cell? in
            let (dx, dy) = offsets[direction]!
            let neighbor = Cell(query.cell.x + sign * dx, query.cell.y + sign * dy)
            return (0 ..< query.width).contains(neighbor.x) && (0 ..< query.height).contains(neighbor.y) ? neighbor : nil
        }
        return Neighborhood(neighbors, degree: neighbors.count)
    }

    var scenario: VerificationScenario {
        VerificationScenario(
            id,
            input: GridQuery.self,
            generate: GridQuery.generate,
            discovery: Discovery(classify: { $0.features }),
            validate: { try $0.validate() },
            check: { sample, output in
                let actual = try output.decode(Neighborhood.self)
                let expected = self.expected(sample)
                try require(
                    actual == expected,
                    self.rawValue + " agrees with directed grid geometry",
                    expected,
                    actual,
                    ["cell": json(sample.cell)]
                )
            },
            reduce: shrinking { $0.smaller },
            metrics: { ["cells": $0.width * $0.height, "directions": $0.directions.count] },
            present: { sample, _, root in
                let anchor =
                    switch self {
                        case .lookup: "public func edge(from"
                        case .incoming: "public func incomingEdges"
                        case .outgoing: "public func outgoingEdges"
                    }
                return Presentation(
                    summary: "\(sample.width)×\(sample.height) grid, moves \(sample.directions.map(\.rawValue))",
                    query: "\(self.rawValue) at (\(sample.cell.x), \(sample.cell.y))",
                    inspect: locate(
                        "Sources/Graphs/GraphImplementations/GridGraph.swift",
                        anchor,
                        "Check the bounds of both endpoints and the direction of movement.",
                        root: root
                    ),
                    probe: probeCase("GridNeighborhood", self.rawValue, root: root)
                )
            }
        )
    }
}
