/// Chooses the order of the stops from the cost of each leg.
///
/// Stops are numbered from zero. The number after the last stop is the source in a row, and the destination in a column.
/// A route written as `[stopCount] + order + [stopCount]` therefore reads every leg the same way.
@usableFromInline
struct StopOrder<Cost: AdditiveArithmetic & Comparable> {
    @usableFromInline let stopCount: Int
    /// Nil where the column cannot be reached from the row.
    @usableFromInline var legs: [Cost?]

    @inlinable
    init(stopCount: Int) {
        self.stopCount = stopCount
        legs = Array(repeating: nil, count: (stopCount + 1) * (stopCount + 1))
    }

    @inlinable
    subscript(row: Int, column: Int) -> Cost? {
        get { legs[row * (stopCount + 1) + column] }
        set { legs[row * (stopCount + 1) + column] = newValue }
    }

    @inlinable
    func solve(_ strategy: StopOrderStrategy, cancellation: GraphCancellation) -> (order: [Int], isOptimal: Bool)? {
        switch strategy.kind {
            case .exact:
                precondition(stopCount <= 16, "The exact strategy supports up to 16 stops. Use '.localSearch' or '.automatic' for more.")
                return exact(cancellation).map { ($0, true) }
            case .automatic where stopCount <= 12:
                return exact(cancellation).map { ($0, true) }
            case .automatic, .localSearch:
                return localSearch(cancellation).map { ($0, false) }
        }
    }

    // MARK: - Exact

    /// Extends the cheapest route through each set of stops by one more stop (Held and Karp).
    @inlinable
    func exact(_ cancellation: GraphCancellation) -> [Int]? {
        guard stopCount > 0 else { return self[0, 0] == nil ? nil : [] }
        let sets = 1 << stopCount
        // The cheapest route that makes the stops in a set and ends at one of them, and the stop before that one.
        var cheapest = [Cost?](repeating: nil, count: sets * stopCount)
        var previous = [UInt8](repeating: 0, count: sets * stopCount)
        for stop in 0 ..< stopCount { cheapest[(1 << stop) * stopCount + stop] = self[stopCount, stop] }
        for set in 1 ..< sets {
            guard !cancellation.hasRunOut else { return nil }
            for last in 0 ..< stopCount {
                guard let cost = cheapest[set * stopCount + last] else { continue }
                for next in 0 ..< stopCount where set & (1 << next) == 0 {
                    guard let leg = self[last, next] else { continue }
                    let index = (set | 1 << next) * stopCount + next
                    let total = cost + leg
                    if let known = cheapest[index], known <= total { continue }
                    cheapest[index] = total
                    previous[index] = UInt8(truncatingIfNeeded: last)
                }
            }
        }

        var best: (cost: Cost, last: Int)?
        for last in 0 ..< stopCount {
            guard let cost = cheapest[(sets - 1) * stopCount + last], let leg = self[last, stopCount] else { continue }
            if let best, best.cost <= cost + leg { continue }
            best = (cost + leg, last)
        }
        guard var last = best?.last else { return nil }
        var set = sets - 1
        var order = [last]
        while order.count < stopCount {
            let before = Int(previous[set * stopCount + last])
            set &= ~(1 << last)
            order.append(before)
            last = before
        }
        order.reverse()
        return order
    }

    // MARK: - Local search

    /// Compares routes by their missing legs first, so a move never trades a possible route for an impossible one.
    @usableFromInline
    struct Score: Comparable {
        @usableFromInline var missing = 0
        @usableFromInline var cost = Cost.zero

        @inlinable init() {}

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.missing == rhs.missing ? lhs.cost < rhs.cost : lhs.missing < rhs.missing
        }

        @inlinable
        mutating func add(_ leg: Cost?) {
            if let leg { cost += leg } else { missing += 1 }
        }

        @inlinable
        func adding(_ legs: Cost?...) -> Self {
            var sum = self
            for leg in legs { sum.add(leg) }
            return sum
        }
    }

    /// The cost of consecutive legs.
    @inlinable
    func score(_ route: [Int]) -> Score {
        var score = Score()
        for index in route.indices.dropLast() { score.add(self[route[index], route[index + 1]]) }
        return score
    }

    @inlinable
    func localSearch(_ cancellation: GraphCancellation) -> [Int]? {
        // Reaching a stop also reaches everything beyond it. If any order works, sorting by the number of stops within reach does.
        let reach = (0 ..< stopCount).map { row in (0 ..< stopCount).reduce(0) { self[row, $1] == nil ? $0 : $0 + 1 } }
        let possible = [stopCount] + (0 ..< stopCount).sorted { (reach[$1], $0) < (reach[$0], $1) } + [stopCount]
        guard score(possible).missing == 0 else { return nil }

        let first = improved(possible, cancellation)
        let second = improved(nearestFirst(), cancellation)
        let best = score(second) < score(first) ? second : first
        return cancellation.hasRunOut ? nil : Array(best[1 ..< stopCount + 1])
    }

    @inlinable
    func nearestFirst() -> [Int] {
        var route = [stopCount]
        var waiting = Array(0 ..< stopCount)
        while !waiting.isEmpty {
            var nearest = 0
            for index in waiting.indices.dropFirst() {
                guard let leg = self[route[route.count - 1], waiting[index]] else { continue }
                if let known = self[route[route.count - 1], waiting[nearest]], known <= leg { continue }
                nearest = index
            }
            route.append(waiting.remove(at: nearest))
        }
        return route + [stopCount]
    }

    /// Applies moves until none makes the route cheaper.
    @inlinable
    func improved(_ start: [Int], _ cancellation: GraphCancellation) -> [Int] {
        var route = start
        var best = score(route)
        // Rounding can make a move look cheaper than it is. Comparing whole routes makes sure that the search ends.
        func accept(_ candidate: [Int]) -> Bool {
            let score = score(candidate)
            guard score < best else { return false }
            route = candidate
            best = score
            return true
        }
        var isImproving = true
        while isImproving {
            isImproving = false
            for first in 1 ..< max(1, stopCount) {
                guard !cancellation.hasRunOut else { return route }
                if let last = reversal(of: route, from: first) {
                    var candidate = route
                    candidate[first ... last].reverse()
                    if accept(candidate) { isImproving = true }
                }
            }
            for length in 1 ... 3 where length < stopCount {
                for first in 1 ... stopCount - length + 1 {
                    guard !cancellation.hasRunOut else { return route }
                    if let candidate = relocation(of: first ..< first + length, in: route), accept(candidate) { isImproving = true }
                }
            }
        }
        return route
    }

    /// Finds a part starting at `first` that costs less in reverse. The legs inside it can differ in each direction.
    @inlinable
    func reversal(of route: [Int], from first: Int) -> Int? {
        var forward = Score()
        var backward = Score()
        for last in first + 1 ... stopCount {
            forward.add(self[route[last - 1], route[last]])
            backward.add(self[route[last], route[last - 1]])
            let old = forward.adding(self[route[first - 1], route[first]], self[route[last], route[last + 1]])
            let new = backward.adding(self[route[first - 1], route[last]], self[route[first], route[last + 1]])
            if new < old { return last }
        }
        return nil
    }

    /// Moves a few consecutive stops to a cheaper place on the route, in either direction.
    @inlinable
    func relocation(of part: Range<Int>, in route: [Int]) -> [Int]? {
        let stops = Array(route[part])
        var rest = route
        rest.removeSubrange(part)
        let gap = part.lowerBound - 1
        let current = score(stops).adding(self[route[gap], stops[0]], self[stops[stops.count - 1], route[part.upperBound]])
        for stops in stops.count == 1 ? [stops] : [stops, stops.reversed()] {
            let moved = score(stops).adding(self[rest[gap], rest[gap + 1]])
            for index in rest.indices.dropLast() where index != gap {
                let old = current.adding(self[rest[index], rest[index + 1]])
                let new = moved.adding(self[rest[index], stops[0]], self[stops[stops.count - 1], rest[index + 1]])
                guard new < old else { continue }
                rest.insert(contentsOf: stops, at: index + 1)
                return rest
            }
        }
        return nil
    }
}
