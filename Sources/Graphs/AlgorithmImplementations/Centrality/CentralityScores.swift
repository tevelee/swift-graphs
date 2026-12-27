#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension DescriptorIndex {
        /// Restore descriptor keys only when publishing scores. Even the last hash can cancel the task.
        @usableFromInline
        func centralityValues(_ scores: [Double], scalingBy factor: Double = 1, cancellation: GraphCancellation) -> [Descriptor: Double]? {
            guard !cancellation.hasRunOut else { return nil }
            var values = [Descriptor: Double](minimumCapacity: descriptors.count)
            cancellation.forEach(descriptors.enumerated()) { i, vertex in
                values[vertex] = scores[i] * factor
            }
            return cancellation.hasRunOut ? nil : values
        }

        @usableFromInline
        func centralityResult(_ scores: [Double], scalingBy factor: Double = 1, cancellation: GraphCancellation) -> CentralityResult<Descriptor> {
            guard let values = centralityValues(scores, scalingBy: factor, cancellation: cancellation) else { return .incomplete }
            return CentralityResult(values: values, vertices: descriptors)
        }
    }
#endif
