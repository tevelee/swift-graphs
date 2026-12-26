/// A descriptor with a number. A graph gives each new one a higher number than all before it.
///
/// Listed in the order of creation, such descriptors are sorted. They can be found without a hash table, which every
/// removal would have to correct.
@usableFromInline
protocol SerialDescriptor: Hashable, Sendable {
    var serialNumber: Int { get }
}

extension Array where Element: SerialDescriptor {
    /// The position of a descriptor in a list in the order of creation, or `nil` if it is absent.
    /// - Complexity: O(1) until a descriptor is removed, then O(log *k*) for *k* missing numbers.
    @inlinable
    func serialPosition(of element: Element) -> Int? {
        position(ofSerialNumber: element.serialNumber) { $0.serialNumber }
    }

    /// The position at which a descriptor keeps the list in the order of creation.
    /// - Complexity: O(1) after the last descriptor, otherwise O(log n).
    @inlinable
    func serialInsertionPosition(of element: Element) -> Int {
        guard let last, element.serialNumber < last.serialNumber else { return count }
        var low = 0
        var high = count - 1
        while low < high {
            let middle = (low + high) / 2
            if self[middle].serialNumber < element.serialNumber { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// The positions of several descriptors in ascending order, each once. Absent descriptors have none.
    @inlinable
    func serialPositions(of elements: [Element]) -> [Int] {
        var positions: [Int] = []
        // Most callers list the descriptors in one or two ascending runs, which sort in linear time.
        for position in elements.compactMap(serialPosition).sorted() where position != positions.last {
            positions.append(position)
        }
        return positions
    }
}

extension Array {
    /// The position of the element with a number. The numbers must be in ascending order.
    @inlinable
    @inline(__always)
    func position(ofSerialNumber number: Int, serialNumber: (Element) -> Int) -> Int? {
        guard let first = first.map(serialNumber), let last = last.map(serialNumber) else { return nil }
        guard number >= first, number <= last else { return nil }
        // Each missing number before the descriptor moves it forward by one place.
        let missing = last - first + 1 - count
        var high = number - first
        var low = Swift.max(0, high - missing)
        high = Swift.min(high, count - 1)
        while low < high {
            let middle = (low + high) / 2
            if serialNumber(self[middle]) < number { low = middle + 1 } else { high = middle }
        }
        return serialNumber(self[low]) == number ? low : nil
    }

    /// Removes the elements at several positions, and moves each remaining one at most once.
    /// - Parameter positions: Different positions in ascending order.
    @inlinable
    mutating func remove(atAscending positions: [Int]) {
        guard var target = positions.first else { return }
        withUnsafeMutableBufferPointer { elements in
            guard let start = elements.baseAddress else { return }
            for (index, position) in positions.enumerated() {
                let next = index + 1 < positions.count ? positions[index + 1] : elements.count
                let kept = next - position - 1
                (start + target).update(from: start + position + 1, count: kept)
                target += kept
            }
        }
        removeLast(positions.count)
    }
}
