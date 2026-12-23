#if canImport(SwiftUI)
    import SwiftUI

    /// Puts each vertex at a position of your choice, such as a place on a map.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct FixedGraphLayout: GraphLayout, Hashable, @unchecked Sendable {
        // The keys are values that nobody changes.
        private let positions: [AnyHashable: CGPoint]

        /// Creates a layout from positions.
        ///
        /// - Parameter positions: The center of each vertex, measured from the top left corner of the diagram. A vertex without a position goes
        ///   to that corner.
        public init(_ positions: [some Hashable: CGPoint]) {
            self.positions = Dictionary(uniqueKeysWithValues: positions.map { (AnyHashable($0), $1) })
        }

        public func arrange(_ placement: inout GraphPlacement) {
            for vertex in placement.vertices { placement.place(vertex, at: positions[vertex.id] ?? .zero) }
        }

        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.positions == rhs.positions }

        public func hash(into hasher: inout Hasher) { hasher.combine(positions.count) }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension GraphLayout where Self == FixedGraphLayout {
        /// Puts each vertex at a position of your choice, such as a place on a map.
        ///
        /// - Parameter positions: The center of each vertex, measured from the top left corner of the diagram.
        /// - Returns: A layout with your positions.
        public static func fixed(_ positions: [some Hashable: CGPoint]) -> Self { .init(positions) }
    }
#endif
