/// Arranges numbered vertices in layers, following Sugiyama, Tagawa and Toda.
///
/// Links between distant layers get a node in every layer they pass. These bends have numbers after those of the vertices.
@usableFromInline
struct LayeredDrawingCore {
    @usableFromInline
    struct Link: Hashable {
        @usableFromInline var source: Int
        @usableFromInline var destination: Int

        @usableFromInline
        init(from source: Int, to destination: Int) {
            self.source = source
            self.destination = destination
        }

        var reversed: Link { Link(from: destination, to: source) }
    }

    private var widths: [Double]
    private let spacing: Double
    private let layerSpacing: Double
    private let vertexCount: Int

    /// Links that point down, without loops and repetitions.
    private var downward: [Link] = []
    /// The nodes along each downward link, including its ends.
    private var chains: [Link: [Int]] = [:]

    private var layers: [[Int]] = []
    private var layer: [Int]
    /// The index of each node in its layer.
    private var place: [Int] = []
    private var above: [[Int]]
    private var below: [[Int]]
    private var x: [Double] = []
    @usableFromInline private(set) var width = 0.0

    @usableFromInline
    init(widths: [Double], links: [Link], spacing: Double, layerSpacing: Double) {
        precondition(spacing >= 0 && layerSpacing >= 0 && widths.allSatisfy { $0 >= 0 }, "Spacing and widths cannot be negative.")
        self.widths = widths
        self.spacing = spacing
        self.layerSpacing = layerSpacing
        vertexCount = widths.count
        layer = Array(repeating: 0, count: widths.count)
        above = Array(repeating: [], count: widths.count)
        below = above
        assignLayers(links)
    }

    /// Orders and positions all nodes, unless `isInterrupted` returns true.
    @usableFromInline
    mutating func arrange(isInterrupted: () -> Bool) {
        addBends()
        reduceCrossings(isInterrupted)
        position(isInterrupted)
    }

    // MARK: - Result

    @usableFromInline var height: Double { Double(max(0, layers.count - 1)) * layerSpacing }

    @usableFromInline var vertexLayers: [[Int]] { layers.map { $0.filter { $0 < vertexCount } } }

    @usableFromInline
    func point(_ node: Int) -> DrawingPoint { DrawingPoint(x: x[node], y: Double(layer[node]) * layerSpacing) }

    @usableFromInline
    func pointsUp(_ link: Link) -> Bool { layer[link.source] > layer[link.destination] }

    @usableFromInline
    func points(along link: Link) -> [DrawingPoint] {
        if let chain = chains[link] { return chain.map(point) }
        if let chain = chains[link.reversed] { return chain.reversed().map(point) }
        return [point(link.source)]
    }

    // MARK: - Layers

    private mutating func assignLayers(_ links: [Link]) {
        let order = orient(links)
        for vertex in order {
            for next in below[vertex] { layer[next] = max(layer[next], layer[vertex] + 1) }
        }
        let last = layer.max() ?? 0
        // Move vertices toward the side with more links, which makes these links shorter.
        for round in 0 ..< 10 {
            var hasMoved = false
            for vertex in round.isMultiple(of: 2) ? order.reversed() : order where above[vertex].count != below[vertex].count {
                let target =
                    above[vertex].count > below[vertex].count
                    ? (above[vertex].map { layer[$0] }.max() ?? -1) + 1
                    : (below[vertex].map { layer[$0] }.min() ?? last + 1) - 1
                if layer[vertex] != target {
                    layer[vertex] = target
                    hasMoved = true
                }
            }
            if !hasMoved { break }
        }
        layers = Array(repeating: [], count: vertexCount == 0 ? 0 : last + 1)
    }

    /// Turns links around that close a cycle in a depth-first search. Returns the vertices so that every link points forward.
    private mutating func orient(_ links: [Link]) -> [Int] {
        var outgoing = [[Int]](repeating: [], count: vertexCount)
        var isDestination = [Bool](repeating: false, count: vertexCount)
        var known: Set<Link> = []
        for link in links where link.source != link.destination && known.insert(link).inserted {
            outgoing[link.source].append(link.destination)
            isDestination[link.destination] = true
        }
        enum State { case new, active, finished }
        var states = [State](repeating: .new, count: vertexCount)
        var finished: [Int] = []
        known = []
        for start in (0 ..< vertexCount).filter({ !isDestination[$0] }) + (0 ..< vertexCount).filter({ isDestination[$0] })
        where states[start] == .new {
            states[start] = .active
            var active = [(vertex: start, next: 0)]
            while let (vertex, next) = active.last {
                guard next < outgoing[vertex].count else {
                    states[vertex] = .finished
                    finished.append(vertex)
                    active.removeLast()
                    continue
                }
                active[active.count - 1].next += 1
                let target = outgoing[vertex][next]
                let link = states[target] == .active ? Link(from: target, to: vertex) : Link(from: vertex, to: target)
                if known.insert(link).inserted {
                    downward.append(link)
                    below[link.source].append(link.destination)
                    above[link.destination].append(link.source)
                }
                if states[target] == .new {
                    states[target] = .active
                    active.append((target, 0))
                }
            }
        }
        return finished.reversed()
    }

    // MARK: - Order

    private mutating func addBends() {
        above = Array(repeating: [], count: vertexCount)
        below = above
        for link in downward {
            var chain = [link.source]
            for passed in layer[link.source] + 1 ..< layer[link.destination] {
                chain.append(layer.count)
                layer.append(passed)
                widths.append(0)
                above.append([])
                below.append([])
            }
            chain.append(link.destination)
            for (upper, lower) in zip(chain, chain.dropFirst()) {
                below[upper].append(lower)
                above[lower].append(upper)
            }
            chains[link] = chain
        }
    }

    private enum Start: CaseIterable { case down, up, both }

    /// Lists nodes as a depth-first search finds them. Going down draws a tree without crossings.
    private mutating func startOrder(_ start: Start) {
        var isListed = [Bool](repeating: false, count: layer.count)
        for index in layers.indices { layers[index] = [] }
        for root in 0 ..< vertexCount where start == .both || (start == .down ? above : below)[root].isEmpty {
            var waiting = [root]
            while let node = waiting.popLast() {
                guard !isListed[node] else { continue }
                isListed[node] = true
                layers[layer[node]].append(node)
                if start != .down { waiting.append(contentsOf: above[node].reversed()) }
                if start != .up { waiting.append(contentsOf: below[node].reversed()) }
            }
        }
        for index in layers.indices { updatePlaces(index) }
    }

    private mutating func updatePlaces(_ index: Int) {
        for (position, node) in layers[index].enumerated() { place[node] = position }
    }

    /// Improves several start orders and keeps the best result.
    private mutating func reduceCrossings(_ isInterrupted: () -> Bool) {
        place = Array(repeating: 0, count: layer.count)
        var best = layers
        var fewest = Int.max
        for start in Start.allCases where fewest > 0 {
            startOrder(start)
            var failures = 0
            var last = Int.max
            for round in 0 ..< 24 where fewest > 0 && failures < 4 {
                guard !isInterrupted() else { return }
                if round > 0 { improveOrder(round) }
                let count = crossings()
                if count < fewest { (best, fewest) = (layers, count) }
                failures = count < last ? 0 : failures + 1
                last = min(last, count)
            }
        }
        layers = best
        for index in layers.indices { updatePlaces(index) }
    }

    private mutating func improveOrder(_ round: Int) {
        let isMirrored = round % 4 > 1
        if round.isMultiple(of: 2) {
            for index in layers.indices.dropLast().reversed() { sort(index, by: below, isMirrored: isMirrored) }
        } else {
            for index in layers.indices.dropFirst() { sort(index, by: above, isMirrored: isMirrored) }
        }
        for index in layers.indices { moveNodes(index) }
    }

    /// Sorts a layer by the average place of the neighbors in the layer before. Nodes without such neighbors stay.
    private mutating func sort(_ index: Int, by neighbors: [[Int]], isMirrored: Bool) {
        let nodes = layers[index]
        let movable = nodes.indices.filter { !neighbors[nodes[$0]].isEmpty }
        // Older compilers need the steps one by one to check the types in time.
        let entries: [(average: Double, slot: Int)] = movable.map { slot in
            let near = neighbors[nodes[slot]]
            let sum = near.reduce(0) { $0 + place[$1] }
            return (Double(sum) / Double(near.count), slot)
        }
        let sorted = entries.sorted { left, right in
            guard left.average == right.average else { return left.average < right.average }
            return isMirrored ? left.slot > right.slot : left.slot < right.slot
        }
        for (slot, entry) in zip(movable, sorted) { layers[index][slot] = nodes[entry.slot] }
        updatePlaces(index)
    }

    /// Moves each node to the place in its layer with the fewest crossings, up to 40 places away.
    /// It stops looking in one direction once the crossings add up. Going on finds hardly any better place, but takes far longer.
    private mutating func moveNodes(_ index: Int) {
        typealias Node = (node: Int, above: [Int], below: [Int])
        var nodes = layers[index].map { node -> Node in
            (node, above[node].map { place[$0] }.sorted(), below[node].map { place[$0] }.sorted())
        }
        // The crossings to add when the right node moves to the left of the other one.
        func change(_ left: Node, _ right: Node) -> Int {
            crossings(right.above, left.above) + crossings(right.below, left.below)
                - crossings(left.above, right.above) - crossings(left.below, right.below)
        }
        for _ in 0 ..< 2 {
            var hasMoved = false
            for start in nodes.indices {
                let node = nodes[start]
                var best = (change: 0, slot: start)
                var total = 0
                for slot in stride(from: start - 1, through: max(0, start - 40), by: -1) {
                    total += change(nodes[slot], node)
                    if total < best.change { best = (total, slot) }
                    if total > best.change + 2 { break }
                }
                total = 0
                for slot in stride(from: start + 1, through: min(nodes.count - 1, start + 40), by: 1) {
                    total += change(node, nodes[slot])
                    if total < best.change { best = (total, slot) }
                    if total > best.change + 2 { break }
                }
                guard best.slot != start else { continue }
                nodes.remove(at: start)
                nodes.insert(node, at: best.slot)
                hasMoved = true
            }
            if !hasMoved { break }
        }
        layers[index] = nodes.map(\.node)
        updatePlaces(index)
    }

    /// Counts pairs in which the left node has the neighbor further to the right. Both lists are sorted.
    private func crossings(_ left: [Int], _ right: [Int]) -> Int {
        var count = 0
        var passed = 0
        for place in left {
            while passed < right.count, right[passed] < place { passed += 1 }
            count += passed
        }
        return count
    }

    private func crossings() -> Int {
        var total = 0
        for (upper, lower) in zip(layers, layers.dropFirst()) {
            // A Fenwick tree counts how many earlier links end further to the right.
            var tree = [Int](repeating: 0, count: lower.count + 1)
            var added = 0
            for node in upper {
                let ends = below[node].map { place[$0] }
                for end in ends {
                    var before = 0
                    var index = end + 1
                    while index > 0 {
                        before += tree[index]
                        index &= index - 1
                    }
                    total += added - before
                }
                for end in ends {
                    var index = end + 1
                    while index < tree.count {
                        tree[index] += 1
                        index += index & -index
                    }
                }
                added += ends.count
            }
        }
        return total
    }

    // MARK: - Positions

    /// Keeps the horizontal distances along the links short, one layer at a time.
    private mutating func position(_ isInterrupted: () -> Bool) {
        x = Array(repeating: 0, count: layer.count)
        for nodes in layers {
            for (left, right) in zip(nodes, nodes.dropFirst()) { x[right] = x[left] + gap(left, right) }
        }
        for index in layers.indices { align(index, above: true, below: false, isEven: true) }
        for index in layers.indices.reversed() { align(index, above: false, below: true, isEven: true) }
        for round in 0 ..< 50 {
            guard !isInterrupted() else { return }
            let before = x
            // Even pulls center parents over their children. Later rounds keep that and straighten the links.
            let isEven = round < 10
            for index in round.isMultiple(of: 2) ? Array(layers.indices) : layers.indices.reversed() {
                align(index, above: true, below: true, isEven: isEven)
            }
            if !isEven, zip(before, x).allSatisfy({ abs($0 - $1) <= spacing * 0.001 }) { break }
        }
        let left = x.indices.map { x[$0] - widths[$0] / 2 }.min() ?? 0
        for node in x.indices { x[node] -= left }
        width = x.indices.map { x[$0] + widths[$0] / 2 }.max() ?? 0
    }

    private func gap(_ left: Int, _ right: Int) -> Double {
        (widths[left] + widths[right]) / 2 + (max(left, right) < vertexCount ? spacing : spacing / 2)
    }

    /// Moves the nodes of a layer as close to their neighbors as the gaps allow.
    ///
    /// Without gaps, every node would go to the weighted average of its neighbors. Nodes that would come too close form a block, which
    /// goes to the average of what its nodes want. Unless `isEven` is true, far neighbors have less weight, so many links become vertical.
    private mutating func align(_ index: Int, above usesAbove: Bool, below usesBelow: Bool, isEven: Bool) {
        var blocks: [(target: Double, weight: Double, count: Int)] = []
        var offsets: [Double] = []
        let nodes = layers[index]
        let scale = max(spacing, 0.001) / 10
        for (slot, node) in nodes.enumerated() {
            offsets.append(slot == 0 ? 0 : offsets[slot - 1] + gap(nodes[slot - 1], node))
            var sum = 0.0
            var weight = 0.0
            for neighbor in (usesAbove ? above[node] : []) + (usesBelow ? below[node] : []) {
                // Keep the middle parts of long links straight.
                let importance = node < vertexCount ? (neighbor < vertexCount ? 1.0 : 2.0) : (neighbor < vertexCount ? 2.0 : 8.0)
                let pull = isEven ? importance : importance / (scale + abs(x[neighbor] - x[node]))
                sum += pull * x[neighbor]
                weight += pull
            }
            // A node without neighbors gives way to all others.
            var block = weight == 0 ? (target: x[node], weight: isEven ? 0.001 : 0.000_001 / scale, count: 1) : (target: sum / weight, weight: weight, count: 1)
            block.target -= offsets[slot]
            while let previous = blocks.last, previous.target >= block.target {
                blocks.removeLast()
                let weight = previous.weight + block.weight
                let target = (previous.target * previous.weight + block.target * block.weight) / weight
                block = (target, weight, previous.count + block.count)
            }
            blocks.append(block)
        }
        var slot = 0
        for block in blocks {
            for _ in 0 ..< block.count {
                x[nodes[slot]] = block.target + offsets[slot]
                slot += 1
            }
        }
    }
}
