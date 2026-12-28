#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension StateExpandedGraphView: RowLookup where Base.VertexDescriptor: Hashable, State: Hashable {
        static var needsPrefix: Bool { true }
        static var usesIncomingRow: Bool { false }
        static var isLazy: Bool { true }
        static var sortsBothDirections: Bool { false }

        func independentReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? { nil }

        func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
            // Lookup and traversal advance a single producer. Keep accepted steps
            // in order, and only retain a raw edge while its callbacks are pending.
            var unopened: Base.OutgoingEdges?
            var iterator: Base.OutgoingEdges.Iterator?
            var retained: AnyIterator<Base.EdgeDescriptor>?
            var pending: Base.EdgeDescriptor?
            var steps: [EdgeDescriptor] = []
            var exhausted = false

            func advance(_ cancellation: GraphCancellation) -> Bool {
                guard !exhausted, !cancellation.hasRunOut else { return false }
                if iterator == nil, retained == nil {
                    let row = unopened ?? base.outgoingEdges(of: vertex.vertex)
                    if cancellation.hasRunOut {
                        // A single-pass provider can cancel while handing us its only
                        // sequence. Defer makeIterator until retry. A checked eager
                        // producer may have returned a partial array, so retry it.
                        if !GraphCancellation(Base.self).enabled || Base.OutgoingEdges.self is any CancellationCheckedSequence.Type {
                            unopened = row
                        }
                        return false
                    }
                    unopened = nil
                    // A checked public iterator discards the edge that interrupted
                    // the task. Save it here so the next attempt can retry its step.
                    retained = IncidencePrefix<Base.OutgoingEdges.Iterator>.retainedIterator(row)
                    if retained == nil { iterator = row.makeIterator() }
                }
                while !cancellation.hasRunOut {
                    guard let edge = pending ?? iterator?.next() ?? retained?.next() else {
                        if retained != nil, cancellation.hasRunOut { return false }
                        retained = nil
                        iterator = nil
                        if cancellation.hasRunOut {
                            // A checked input may itself have stopped mid-row.
                            // Restart it on retry, without publishing a partial row.
                            steps.removeAll()
                        } else {
                            exhausted = true
                        }
                        return false
                    }
                    pending = edge
                    guard !cancellation.hasRunOut else { return false }
                    let value = step(from: vertex, along: edge, checkCallbacks: cancellation.enabled)
                    guard !cancellation.hasRunOut else { return false }
                    pending = nil
                    if let value {
                        steps.append(value)
                        return true
                    }
                }
                return false
            }

            let lookup = IncidenceLookup<VertexDescriptor, EdgeDescriptor> { index, target, cancellation, accepts in
                if index.complete { return .answer(index.matches[target]) }
                var offset = 0
                while !cancellation.hasRunOut, offset < steps.count || advance(cancellation) {
                    let candidate = steps[offset]
                    if accepts(candidate.destination, candidate) {
                        guard !cancellation.hasRunOut else { return .answer(nil) }
                        index.remember(candidate, for: target, cancellation: cancellation)
                        return .answer(candidate)
                    }
                    offset += 1
                }
                return cancellation.hasRunOut ? .answer(nil) : .exhausted
            }
            return .init(lookup: lookup) { _, cancellation in
                while advance(cancellation) {}
                return cancellation.hasRunOut ? [] : steps
            }
        }
    }
#endif
