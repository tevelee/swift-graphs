extension Sequence {
    /// Reads a value for each key in iteration order.
    @_disfavoredOverload  // Keep the standard map fast to resolve in chains of key-path projections.
    @inlinable
    public func map<Value>(_ values: some PropertyMap<Element, Value>) -> [Value] { map { values[$0] } }

    /// Reads each key once in iteration order and skips missing values.
    /// Repeated keys keep their place. Only the outer optional is removed.
    /// Use `map(_:)` to keep one result per input key.
    /// - Complexity: O(n) for n keys with constant-time reads.
    @_disfavoredOverload
    @inlinable
    public func compactMap<Value>(_ values: some PropertyMap<Element, Value?>) -> [Value] {
        compactMap { values[$0] }
    }

    // With an existential parameter Swift can rule out the map overload when a closure
    // contains an error. Open each map once so the loop can specialize for its type.
    /// Retains elements marked true in the supplied map.
    @inlinable
    public func filter(_ included: any PropertyMap<Element, Bool>) -> [Element] {
        func select(_ map: some PropertyMap<Element, Bool>) -> [Element] {
            filter { map[$0] }
        }
        return select(included)
    }
    /// Stably sorts elements by ascending property value. Use a stable map throughout the sort.
    ///
    /// Reads the map once per occurrence in iteration order, including repeated keys.
    /// Elements with equal values keep their relative order.
    /// - Complexity: O(n log n) comparisons and O(n) space for the elements and their values.
    @inlinable
    public func sorted<V: Comparable>(by values: some PropertyMap<Element, V>) -> [Element] {
        var entries = map { ($0, values[$0]) }
        entries.sort { $0.1 < $1.1 }
        return entries.map(\.0)
    }
    /// Returns the first element with the smallest property value.
    ///
    /// Reads the map once per occurrence in iteration order, including repeated keys.
    /// - Complexity: O(n) comparisons and O(1) additional space.
    @inlinable
    public func min<V: Comparable>(by values: any PropertyMap<Element, V>) -> Element? {
        func extremum(_ map: some PropertyMap<Element, V>) -> Element? {
            self.lazy.map { (element: $0, value: map[$0]) }
                .min { $0.value < $1.value }?.element
        }
        return extremum(values)
    }
    /// Returns the first element with the largest property value.
    ///
    /// Reads the map once per occurrence in iteration order, including repeated keys.
    /// - Complexity: O(n) comparisons and O(1) additional space.
    @inlinable
    public func max<V: Comparable>(by values: any PropertyMap<Element, V>) -> Element? {
        func extremum(_ map: some PropertyMap<Element, V>) -> Element? {
            self.lazy.map { (element: $0, value: map[$0]) }
                .max { $0.value < $1.value }?.element
        }
        return extremum(values)
    }
    /// Adds property values in sequence order, starting at zero.
    @inlinable
    public func sum<V: AdditiveArithmetic>(of values: some PropertyMap<Element, V>) -> V {
        reduce(.zero) { $0 + values[$1] }
    }
}

extension Sequence {
    /// Indexes keys by property value, preserving order and repetitions within each group.
    /// Reads the map once per occurrence. Expected O(n) time and space for constant-time reads.
    @inlinable
    public func grouped<Value: Hashable>(by values: some PropertyMap<Element, Value>) -> [Value: [Element]] {
        Dictionary(grouping: self) { values[$0] }
    }
}
