#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Smallest-last and DSatur both resolve equal priorities in vertex-list order.
    /// Priorities only improve, so a newer queue entry always precedes the older one.
    @usableFromInline
    struct VertexPriority: Comparable {
        @usableFromInline let index: Int
        @usableFromInline let degree: Int
        @usableFromInline let saturation: Int

        @inlinable
        init(index: Int, degree: Int, saturation: Int = 0) {
            self.index = index
            self.degree = degree
            self.saturation = saturation
        }

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool {
            (-lhs.saturation, lhs.degree, lhs.index) < (-rhs.saturation, rhs.degree, rhs.index)
        }
    }
#endif
