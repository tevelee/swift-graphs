#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    /// The order of accepted links depends on the strategy. Round only once,
    /// after every component has contributed its selected weights.
    @usableFromInline
    struct SpanningWeight<Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline let type: (any BinaryFloatingPoint.Type)?
        @usableFromInline var floating = BinarySum<Weight>()
        @usableFromInline var distance = RelaxationDistance<Weight>.zero

        @inlinable init() {
            type = Weight.self as? any BinaryFloatingPoint.Type
        }

        @inlinable
        mutating func add(_ weight: Weight) {
            if let type {
                floating.add(weight, as: type)
            } else {
                distance += RelaxationDistance(weight)
            }
        }

        @inlinable var result: RelaxationDistance<Weight> {
            type == nil ? distance : RelaxationDistance(floating.rounded())
        }
    }
#endif
