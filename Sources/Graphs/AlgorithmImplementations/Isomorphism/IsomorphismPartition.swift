#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    /// Divides the vertices of two graphs into classes that no isomorphism can mix.
    ///
    /// Positions below `half` belong to the first graph, and the rest to the second. Two vertices share a class
    /// only if they have as many edges, in each direction, to every other class.
    struct IsomorphismPartition {
        typealias Row = [(vertex: Int, count: Int)]

        private let half: Int
        private let outgoing: [Row]
        private let incoming: [Row]

        /// Every position, grouped by class. Each class is a contiguous range.
        private var order: [Int]
        private var place: [Int]
        private var classes: [Int]
        private var ranges: [Range<Int>]
        private var parents = [0]

        private var pending = [0]
        private var isPending = [true]
        private var counts: [Int]

        /// Starts with a single class. Call ``refine(_:)`` before reading the classes.
        init(outgoing: [Row], incoming: [Row]) {
            self.outgoing = outgoing
            self.incoming = incoming
            half = outgoing.count / 2
            order = Array(outgoing.indices)
            place = order
            classes = Array(repeating: 0, count: order.count)
            ranges = [order.indices]
            counts = classes
        }

        /// The number of classes. Pass it to ``restore(_:)`` to undo later splits.
        var classCount: Int { ranges.count }

        /// The first vertex after `previous` in the second graph that shares a class with `source`.
        func candidate(for source: Int, after previous: Int) -> Int? {
            let index = classes[source]
            let members = order[ranges[index]]
            // Rules can reject every member, so reading a large class again for each candidate would take cubic time.
            // Compare the square to half by division. A class spans both graphs and its square may overflow.
            if members.count > 2, members.count > half / members.count {
                return (previous + 1 ..< half).first { classes[$0 + half] == index }
            }
            return members.lazy.map { $0 - half }.filter { $0 > previous && $0 >= 0 }.min()
        }

        /// Gives a pair its own class. Returns false if no isomorphism maps `source` to `target`.
        mutating func match(_ source: Int, with target: Int, cancellation: GraphCancellation) -> Bool {
            let range = ranges[classes[source]]
            guard range.count > 2 else { return true }
            move(source, to: range.upperBound - 1)
            move(target + half, to: range.upperBound - 2)
            // The old class was already compared with every other, so the pair alone distinguishes the rest.
            enqueue(split(classes[source], at: range.upperBound - 2))
            return refine(cancellation)
        }

        /// Undoes every split after the partition had `count` classes.
        mutating func restore(_ count: Int) {
            while ranges.count > count {
                let range = ranges.removeLast()
                let parent = parents.removeLast()
                isPending.removeLast()
                for vertex in order[range] { classes[vertex] = parent }
                ranges[parent] = ranges[parent].lowerBound ..< max(ranges[parent].upperBound, range.upperBound)
            }
        }

        /// Splits classes until their edges no longer tell any members apart.
        /// Returns false once a class has more members from one graph than from the other.
        mutating func refine(_ cancellation: GraphCancellation) -> Bool {
            while let splitter = pending.popLast() {
                isPending[splitter] = false
                let members = Array(order[ranges[splitter]])
                guard !cancellation.hasRunOut, separate(by: members, along: incoming), separate(by: members, along: outgoing) else {
                    for index in pending { isPending[index] = false }
                    pending.removeAll(keepingCapacity: true)
                    return false
                }
            }
            return true
        }

        /// Splits each class by the number of edges between its vertices and `members`.
        private mutating func separate(by members: [Int], along rows: [Row]) -> Bool {
            var marked: [Int: Int] = [:]
            var touched: [Int] = []
            for member in members {
                for (vertex, count) in rows[member] {
                    if counts[vertex] == 0 {
                        // Gather the vertices with an edge at the end of their class.
                        let index = classes[vertex]
                        let size = marked[index, default: 0] + 1
                        marked[index] = size
                        move(vertex, to: ranges[index].upperBound - size)
                        touched.append(vertex)
                    }
                    counts[vertex] += count
                }
            }
            var isBalanced = true
            for (index, size) in marked where isBalanced { isBalanced = divide(index, marked: size) }
            for vertex in touched { counts[vertex] = 0 }
            return isBalanced
        }

        /// Splits one class, whose last `marked` vertices have an edge to the splitter.
        private mutating func divide(_ index: Int, marked: Int) -> Bool {
            let range = ranges[index]
            let start = range.upperBound - marked
            order[start ..< range.upperBound].sort { counts[$0] < counts[$1] }
            for position in start ..< range.upperBound { place[order[position]] = position }

            var pieces = [index]
            var end = range.upperBound
            while end > range.lowerBound {
                let count = counts[order[end - 1]]
                var lower = end
                var balance = 0
                if end <= start {
                    lower = range.lowerBound
                } else {
                    while lower > start, counts[order[lower - 1]] == count {
                        lower -= 1
                        balance += order[lower] < half ? 1 : -1
                    }
                }
                // The vertices without an edge balance if all the others do.
                guard balance == 0 else { return false }
                if lower > range.lowerBound { pieces.append(split(index, at: lower)) }
                end = lower
            }
            if !isPending[index], let largest = pieces.max(by: { ranges[$0].count < ranges[$1].count }) {
                // Edges to the largest piece follow from the edges to the whole class and to the other pieces.
                for piece in pieces where piece != largest { enqueue(piece) }
            } else {
                for piece in pieces where !isPending[piece] { enqueue(piece) }
            }
            return true
        }

        private mutating func split(_ index: Int, at position: Int) -> Int {
            let new = ranges.count
            ranges.append(position ..< ranges[index].upperBound)
            ranges[index] = ranges[index].lowerBound ..< position
            parents.append(index)
            isPending.append(false)
            for vertex in order[ranges[new]] { classes[vertex] = new }
            return new
        }

        private mutating func enqueue(_ index: Int) {
            isPending[index] = true
            pending.append(index)
        }

        private mutating func move(_ vertex: Int, to position: Int) {
            let other = order[position]
            order.swapAt(place[vertex], position)
            place[other] = place[vertex]
            place[vertex] = position
        }
    }
#endif
