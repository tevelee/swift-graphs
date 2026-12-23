#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// Finds a valuable set of vertices without neighbors in the set.
    ///
    /// It first settles vertices with an obvious answer. What is left often falls into small parts that can be solved one by one.
    @usableFromInline
    struct IndependentSetSolver<Value: AdditiveArithmetic & Comparable> {
        @usableFromInline let rows: [[Int]]
        @usableFromInline let values: [Value]
        @usableFromInline var isOpen: [Bool]
        @usableFromInline var isChosen: [Bool]
        @usableFromInline var isOptimal = true
        /// The number of vertices that all proofs together can look at, the number of attempts to improve what they leave open, and the
        /// number of neighbors that those attempts can look at.
        @usableFromInline var limits = (proof: 4_000_000, attempts: 100_000, neighbors: 300_000_000)

        @inlinable
        init(rows: [[Int]], values: [Value], isExcluded: [Bool]) {
            self.rows = rows
            self.values = values
            isOpen = zip(values, isExcluded).map { $0 > .zero && !$1 }
            isChosen = Array(repeating: false, count: rows.count)
        }

        @inlinable
        mutating func solve(_ cancellation: GraphCancellation) {
            settle(cancellation)
            let parts = parts().sorted { $0.count < $1.count }
            let size = parts.reduce(0) { $0 + $1.count }
            // Small parts go first, because they are the most likely to be solved.
            for part in parts {
                guard !cancellation.hasRunOut else { return }
                // Bounds are better if the most valuable vertices come first.
                let members = part.sorted { values[$0] == values[$1] ? rows[$0].count < rows[$1].count : values[$0] > values[$1] }
                var numbers: [Int: Int] = [:]
                for (number, member) in members.enumerated() { numbers[member] = number }
                let inner = members.map { rows[$0].compactMap { numbers[$0] }.sorted() }

                var search = LocalIndependentSetSearch(rows: inner, values: members.map { values[$0] })
                let share = Double(members.count) / Double(size)
                let neighbors = Int(share * Double(limits.neighbors))
                search.run(attempts: 10 * members.count, neighbors: neighbors, cancellation)
                var chosen = search.chosen
                var isProven = false
                if members.count <= 512, limits.proof > 0 {
                    var proof = ExactIndependentSetSearch(rows: inner, values: search.values, budget: limits.proof)
                    if let better = proof.best(in: proof.everything, base: .zero, above: search.value(of: chosen), cancellation) {
                        chosen = better.members
                    }
                    limits.proof = proof.budget
                    isProven = proof.budget > 0
                }
                if !isProven {
                    isOptimal = false
                    let attempts = min(500 * members.count, Int(share * Double(limits.attempts)))
                    search.run(attempts: attempts, neighbors: neighbors, cancellation)
                    if search.value(of: search.chosen) > search.value(of: chosen) { chosen = search.chosen }
                }
                for number in chosen { isChosen[members[number]] = true }
            }
        }

        /// Chooses vertices that are worth more than all their neighbors, and leaves out those with a neighbor that is never worse.
        @inlinable
        mutating func settle(_ cancellation: GraphCancellation) {
            var waiting = Array(rows.indices.reversed())
            var isWaiting = [Bool](repeating: true, count: rows.count)
            func leaveOut(_ vertex: Int, _ isOpen: inout [Bool]) {
                isOpen[vertex] = false
                for neighbor in rows[vertex] where isOpen[neighbor] && !isWaiting[neighbor] {
                    isWaiting[neighbor] = true
                    waiting.append(neighbor)
                }
            }
            while !cancellation.hasRunOut, let vertex = waiting.popLast() {
                isWaiting[vertex] = false
                guard isOpen[vertex] else { continue }
                let near = rows[vertex].filter { isOpen[$0] }
                if isWorth(vertex, atLeast: near) {
                    isChosen[vertex] = true
                    isOpen[vertex] = false
                    for neighbor in near { leaveOut(neighbor, &isOpen) }
                } else if near.count <= 16 {
                    // A neighbor with all these conflicts and no higher value can be replaced by this vertex in every set.
                    for neighbor in near where values[neighbor] <= values[vertex] {
                        if near.allSatisfy({ $0 == neighbor || rows[neighbor].containsSorted($0) }) { leaveOut(neighbor, &isOpen) }
                    }
                }
            }
        }

        @inlinable
        func isWorth(_ vertex: Int, atLeast others: [Int]) -> Bool {
            var total = Value.zero
            for other in others {
                total += values[other]
                if total > values[vertex] { return false }
            }
            return true
        }

        /// The open vertices, divided so that no edge connects two parts.
        @inlinable
        func parts() -> [[Int]] {
            var isLeft = isOpen
            var parts: [[Int]] = []
            for start in isLeft.indices where isLeft[start] {
                isLeft[start] = false
                var part = [start]
                var next = 0
                while next < part.count {
                    for neighbor in rows[part[next]] where isLeft[neighbor] {
                        isLeft[neighbor] = false
                        part.append(neighbor)
                    }
                    next += 1
                }
                parts.append(part)
            }
            return parts
        }
    }

    extension [Int] {
        @inlinable
        func containsSorted(_ element: Int) -> Bool {
            var (low, high) = (0, count)
            while low < high {
                let middle = (low + high) / 2
                if self[middle] < element { low = middle + 1 } else { high = middle }
            }
            return low < count && self[low] == element
        }
    }

    // MARK: - Good sets

    /// Improves a set by small exchanges, and shakes it when none is left (Andrade, Resende and Werneck).
    @usableFromInline
    struct LocalIndependentSetSearch<Value: AdditiveArithmetic & Comparable> {
        @usableFromInline let rows: [[Int]]
        @usableFromInline let values: [Value]
        @usableFromInline var isChosen: [Bool]
        /// The number of chosen neighbors of each vertex.
        @usableFromInline var blockers: [Int]
        @usableFromInline var total = Value.zero
        @usableFromInline var changes: [Int] = []
        @usableFromInline var waiting: [Int] = []
        @usableFromInline var state: UInt64 = 1
        /// The number of neighbors looked at in this run.
        @usableFromInline var seen = 0

        @inlinable
        init(rows: [[Int]], values: [Value]) {
            self.rows = rows
            self.values = values
            isChosen = Array(repeating: false, count: rows.count)
            blockers = Array(repeating: 0, count: rows.count)
        }

        @inlinable
        var chosen: [Int] { rows.indices.filter { isChosen[$0] } }

        @inlinable
        func value(of vertices: [Int]) -> Value { vertices.reduce(.zero) { $0 + values[$1] } }

        @inlinable
        mutating func run(attempts: Int, neighbors: Int, _ cancellation: GraphCancellation) {
            seen = 0
            waiting = rows.indices.reversed()
            improve()
            for _ in 0 ..< attempts {
                guard seen < neighbors, !cancellation.hasRunOut else { return }
                changes.removeAll(keepingCapacity: true)
                let before = total
                // Now and then a single exchange is not enough to get away.
                for _ in 0 ..< (random(below: 16) == 0 ? 3 : 1) {
                    let vertex = random(below: rows.count)
                    if !isChosen[vertex] { choose(vertex) }
                }
                improve()
                if total < before {
                    for vertex in changes.reversed() { toggle(vertex) }
                    total = before
                }
            }
        }

        /// The same sequence every time, so that results can be repeated (SplitMix64).
        @inlinable
        mutating func random(below limit: Int) -> Int {
            state &+= 0x9E37_79B9_7F4A_7C15
            var bits = state
            bits = (bits ^ (bits >> 30)) &* 0xBF58_476D_1CE4_E5B9
            bits = (bits ^ (bits >> 27)) &* 0x94D0_49BB_1331_11EB
            return Int((bits ^ (bits >> 31)) % UInt64(limit))
        }

        @inlinable
        mutating func toggle(_ vertex: Int) {
            seen += rows[vertex].count
            isChosen[vertex].toggle()
            let change = isChosen[vertex] ? 1 : -1
            for neighbor in rows[vertex] { blockers[neighbor] += change }
        }

        @inlinable
        mutating func leaveOut(_ vertex: Int) {
            toggle(vertex)
            total -= values[vertex]
            changes.append(vertex)
            waiting += rows[vertex]
        }

        /// Adds a vertex in place of its neighbors.
        @inlinable
        mutating func choose(_ vertex: Int) {
            if blockers[vertex] > 0 { for neighbor in rows[vertex] where isChosen[neighbor] { leaveOut(neighbor) } }
            toggle(vertex)
            total += values[vertex]
            changes.append(vertex)
            waiting.append(vertex)
        }

        @inlinable
        mutating func improve() {
            // Every exchange adds value. Rounding could still make them go in circles, so their number has a limit.
            var limit = 10 * rows.count + 1000
            while let vertex = waiting.popLast(), limit > 0 {
                seen += rows[vertex].count
                if isChosen[vertex] {
                    guard let (first, second) = replacements(for: vertex) else { continue }
                    leaveOut(vertex)
                    choose(first)
                    choose(second)
                    limit -= 1
                } else if blockers[vertex] == 0 {
                    choose(vertex)
                } else {
                    var inTheWay = Value.zero
                    var last = vertex
                    for neighbor in rows[vertex] where isChosen[neighbor] {
                        inTheWay += values[neighbor]
                        last = neighbor
                    }
                    if values[vertex] > inTheWay {
                        choose(vertex)
                        limit -= 1
                    } else if blockers[vertex] == 1, replacements(for: last) != nil {
                        waiting.append(last)
                    }
                }
            }
            waiting.removeAll(keepingCapacity: true)
        }

        /// Two vertices that only this one keeps out, and that are worth more together.
        @inlinable
        func replacements(for vertex: Int) -> (Int, Int)? {
            let candidates = rows[vertex].lazy.filter { blockers[$0] == 1 }.prefix(32)
            guard candidates.dropFirst().first != nil else { return nil }
            let list = Array(candidates)
            for (index, first) in list.enumerated() {
                for second in list[(index + 1)...] where values[first] + values[second] > values[vertex] {
                    if !rows[first].containsSorted(second) { return (first, second) }
                }
            }
            return nil
        }
    }

    // MARK: - Best sets

    /// Tries each vertex in and out of the set, and skips choices that cannot beat the best set so far.
    @usableFromInline
    struct ExactIndependentSetSearch<Value: AdditiveArithmetic & Comparable> {
        @usableFromInline let values: [Value]
        @usableFromInline let rows: [VertexBits]
        @usableFromInline let everything: VertexBits
        /// The number of vertices it can still look at. The search is incomplete if none is left.
        @usableFromInline var budget: Int

        @inlinable
        init(rows: [[Int]], values: [Value], budget: Int) {
            let empty = VertexBits(capacity: rows.count)
            self.values = values
            self.budget = budget
            self.rows = rows.map { row in
                var bits = empty
                for neighbor in row { bits.insert(neighbor) }
                return bits
            }
            var everything = empty
            for vertex in rows.indices { everything.insert(vertex) }
            self.everything = everything
        }

        /// Returns the best set among the given vertices, if its value and the base together exceed the floor.
        @inlinable
        mutating func best(
            in vertices: VertexBits,
            base: Value,
            above floor: Value?,
            _ cancellation: GraphCancellation
        ) -> (members: [Int], value: Value)? {
            var open = vertices
            var floor = floor
            var members: [Int] = []
            var value = base
            var best: (members: [Int], value: Value)?
            while true {
                settle(&open, &members, &value)
                guard budget > 0, !cancellation.hasRunOut else {
                    budget = 0
                    return best
                }
                guard let first = open.first else { break }
                if let floor, !canExceed(floor, with: open, base: value) { return best }
                let part = connected(to: first, in: open)
                if part != open {
                    // Solve the part on its own, whatever happens in the rest.
                    guard let solved = self.best(in: part, base: .zero, above: nil, cancellation) else { return best }
                    members += solved.members
                    value += solved.value
                    open.subtract(part)
                    continue
                }
                // The vertex with the most neighbors changes the most.
                var choice = (vertex: first, degree: 0)
                open.forEach { vertex in
                    let degree = rows[vertex].commonCount(open)
                    if degree > choice.degree { choice = (vertex, degree) }
                }
                open.remove(choice.vertex)
                var rest = open
                rest.subtract(rows[choice.vertex])
                if let found = self.best(in: rest, base: value + values[choice.vertex], above: floor, cancellation) {
                    best = (members + [choice.vertex] + found.members, found.value)
                    floor = found.value
                }
            }
            if let floor, value <= floor { return best }
            return (members, value)
        }

        /// The same rules that the solver applies to the whole graph.
        @inlinable
        mutating func settle(_ open: inout VertexBits, _ members: inout [Int], _ value: inout Value) {
            var hasChanged = true
            while hasChanged {
                hasChanged = false
                for vertex in values.indices where open.contains(vertex) {
                    budget -= 1
                    var near = open
                    near.formIntersection(rows[vertex])
                    var total = Value.zero
                    var isWorthMore = true
                    var count = 0
                    near.forEach { neighbor in
                        guard isWorthMore else { return }
                        total += values[neighbor]
                        count += 1
                        isWorthMore = total <= values[vertex]
                    }
                    if isWorthMore {
                        members.append(vertex)
                        value += values[vertex]
                        open.remove(vertex)
                        open.subtract(near)
                        hasChanged = hasChanged || count > 0
                    } else {
                        near.forEach { neighbor in
                            guard values[neighbor] <= values[vertex], near.isCovered(by: rows[neighbor], except: neighbor) else { return }
                            open.remove(neighbor)
                            hasChanged = true
                        }
                    }
                }
            }
        }

        /// Divides the vertices into groups in which all are neighbors. A set can have only one of each, at best the most valuable.
        @inlinable
        mutating func canExceed(_ floor: Value, with open: VertexBits, base: Value) -> Bool {
            var groups: [VertexBits] = []
            var bound = base
            for vertex in values.indices where open.contains(vertex) {
                budget -= 1
                if let group = groups.firstIndex(where: { $0.contains(vertex) }) {
                    groups[group].formIntersection(rows[vertex])
                } else {
                    // The vertices are sorted by value, so the first of a group is worth the most.
                    bound += values[vertex]
                    if bound > floor { return true }
                    groups.append(rows[vertex])
                }
            }
            return false
        }

        @inlinable
        func connected(to start: Int, in open: VertexBits) -> VertexBits {
            var part = VertexBits(capacity: rows.count)
            part.insert(start)
            var waiting = [start]
            while let vertex = waiting.popLast() {
                var next = rows[vertex]
                next.formIntersection(open)
                next.subtract(part)
                next.forEach { waiting.append($0) }
                part.formUnion(next)
            }
            return part
        }
    }

    /// A set of vertex numbers, one bit each.
    @usableFromInline
    struct VertexBits: Equatable {
        @usableFromInline var words: [UInt64]

        @inlinable
        init(capacity: Int) { words = Array(repeating: 0, count: (capacity + 63) / 64) }

        @inlinable
        func contains(_ vertex: Int) -> Bool { words[vertex >> 6] & (1 << UInt64(vertex & 63)) != 0 }
        @inlinable
        mutating func insert(_ vertex: Int) { words[vertex >> 6] |= 1 << UInt64(vertex & 63) }
        @inlinable
        mutating func remove(_ vertex: Int) { words[vertex >> 6] &= ~(1 << UInt64(vertex & 63)) }
        @inlinable
        mutating func formUnion(_ other: Self) { for index in words.indices { words[index] |= other.words[index] } }
        @inlinable
        mutating func subtract(_ other: Self) { for index in words.indices { words[index] &= ~other.words[index] } }
        @inlinable
        mutating func formIntersection(_ other: Self) { for index in words.indices { words[index] &= other.words[index] } }

        @inlinable
        func commonCount(_ other: Self) -> Int {
            var count = 0
            for index in words.indices { count += (words[index] & other.words[index]).nonzeroBitCount }
            return count
        }

        @inlinable
        var first: Int? { words.firstIndex { $0 != 0 }.map { $0 << 6 + words[$0].trailingZeroBitCount } }

        /// Whether the other set has all these vertices, apart from the given one.
        @inlinable
        func isCovered(by other: Self, except vertex: Int) -> Bool {
            for index in words.indices {
                var missing = words[index] & ~other.words[index]
                if index == vertex >> 6 { missing &= ~(1 << UInt64(vertex & 63)) }
                if missing != 0 { return false }
            }
            return true
        }

        @inlinable
        func forEach(_ body: (Int) -> Void) {
            for index in words.indices {
                var bits = words[index]
                while bits != 0 {
                    body(index << 6 + bits.trailingZeroBitCount)
                    bits &= bits - 1
                }
            }
        }
    }
#endif
