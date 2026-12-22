/// The graph has a cycle, so the vertices on it would wait for each other forever.
public struct CyclicGraphError<Vertex: Sendable>: Error, CustomStringConvertible {
    /// The vertices of one cycle. Each has an edge to the next one, and the last has an edge to the first.
    public let vertices: [Vertex]

    /// Creates an error from the vertices of a cycle, without repeating the first one at the end.
    public init(vertices: [Vertex]) {
        self.vertices = vertices
    }

    /// The cycle, such as `App → Feed → App`.
    public var description: String {
        "The graph has a cycle: " + (vertices + vertices.prefix(1)).map { "\($0)" }.joined(separator: " → ")
    }
}

extension CyclicGraphError: Equatable where Vertex: Equatable {}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import HeapModule

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable & Sendable {
        #if compiler(>=6.0)
            /// Runs an async operation for each vertex, as soon as the operations it depends on have finished.
            ///
            /// An edge points from a prerequisite to the vertex that needs it. If your edges point from a module to what it
            /// imports, call this on `modules.reversed()`. Vertices that do not depend on each other run at the same time.
            ///
            /// ```swift
            /// let products = try await build.runInTopologicalOrder(maxConcurrentTasks: 4) { module, dependencies in
            ///     try await compile(module, linking: Array(dependencies.values))
            /// }
            /// ```
            ///
            /// When the limit leaves several vertices ready, the one with the longest chain of dependents starts first. If an
            /// operation throws, the others are cancelled and nothing else starts. Cancelling the calling task does the same.
            ///
            /// - Parameters:
            ///   - maxConcurrentTasks: The largest number of operations to run at once, at least one. There is no limit by default.
            ///   - isolation: The actor that reads the graph. It defaults to the caller's.
            ///   - operation: The work for a vertex. It receives the output of each direct prerequisite.
            /// - Returns: The output for every vertex.
            /// - Throws: ``CyclicGraphError`` before any operation starts if the graph has a cycle, the first error an operation
            ///   throws, or `CancellationError`.
            public func runInTopologicalOrder<Output: Sendable>(
                maxConcurrentTasks: Int = .max,
                isolation: isolated (any Actor)? = #isolation,
                operation: @escaping @Sendable (VertexDescriptor, [VertexDescriptor: Output]) async throws -> Output
            ) async throws -> [VertexDescriptor: Output] {
                try await TopologicalRun(self).callAsFunction(limit: maxConcurrentTasks, operation: operation)
            }

            /// Runs an async operation for each vertex, as soon as the operations it depends on have finished.
            ///
            /// Use this when the operations have no output to pass on. An edge points from a prerequisite to the vertex that
            /// needs it. The limit, cancellation and errors work as for operations with an output.
            ///
            /// - Parameters:
            ///   - maxConcurrentTasks: The largest number of operations to run at once, at least one. There is no limit by default.
            ///   - isolation: The actor that reads the graph. It defaults to the caller's.
            ///   - operation: The work for a vertex.
            /// - Throws: ``CyclicGraphError`` before any operation starts if the graph has a cycle, the first error an operation
            ///   throws, or `CancellationError`.
            public func runInTopologicalOrder(
                maxConcurrentTasks: Int = .max,
                isolation: isolated (any Actor)? = #isolation,
                operation: @escaping @Sendable (VertexDescriptor) async throws -> Void
            ) async throws {
                _ = try await TopologicalRun(self).callAsFunction(limit: maxConcurrentTasks) { vertex, _ in try await operation(vertex) }
            }
        #else
            /// Runs an async operation for each vertex, as soon as the operations it depends on have finished.
            public func runInTopologicalOrder<Output: Sendable>(
                maxConcurrentTasks: Int = .max,
                operation: @escaping @Sendable (VertexDescriptor, [VertexDescriptor: Output]) async throws -> Output
            ) async throws -> [VertexDescriptor: Output] {
                try await TopologicalRun(self).callAsFunction(limit: maxConcurrentTasks, operation: operation)
            }

            /// Runs an async operation for each vertex, as soon as the operations it depends on have finished.
            public func runInTopologicalOrder(
                maxConcurrentTasks: Int = .max,
                operation: @escaping @Sendable (VertexDescriptor) async throws -> Void
            ) async throws {
                _ = try await TopologicalRun(self).callAsFunction(limit: maxConcurrentTasks) { vertex, _ in try await operation(vertex) }
            }
        #endif
    }

    /// Copies what the run needs, so the graph itself never leaves the caller's actor.
    private struct TopologicalRun<Vertex: Hashable & Sendable>: Sendable {
        /// Vertices are numbered in listing order.
        let vertices: [Vertex]
        var prerequisites: [[Int]]
        var successors: [[Int]]
        /// The number of vertices on the longest chain that starts at each vertex.
        var chain: [Int]

        init<G: IncidenceGraph & VertexListGraph>(_ graph: G) throws where G.VertexDescriptor == Vertex {
            let sort = graph.topologicalSort(using: .kahn())
            guard !graph.hasRunOut else { throw CancellationError() }
            guard sort.isValid else { throw CyclicGraphError(vertices: sort.cycleVertices) }

            vertices = Array(graph.vertices())
            let number = Dictionary(uniqueKeysWithValues: zip(vertices, vertices.indices))
            prerequisites = Array(repeating: [], count: vertices.count)
            successors = prerequisites
            chain = Array(repeating: 1, count: vertices.count)
            for vertex in sort.sortedVertices.reversed() {
                guard let index = number[vertex] else { continue }
                // Parallel edges are one dependency.
                for successor in Set(graph.successors(of: vertex).compactMap { number[$0] }) {
                    successors[index].append(successor)
                    prerequisites[successor].append(index)
                    chain[index] = max(chain[index], chain[successor] + 1)
                }
            }
            guard !graph.hasRunOut else { throw CancellationError() }
        }

        private struct Ready: Comparable {
            var chain: Int
            var index: Int
            static func < (lhs: Self, rhs: Self) -> Bool { (lhs.chain, rhs.index) < (rhs.chain, lhs.index) }
        }

        func callAsFunction<Output: Sendable>(
            limit: Int,
            operation: @escaping @Sendable (Vertex, [Vertex: Output]) async throws -> Output
        ) async throws -> [Vertex: Output] {
            precondition(limit > 0, "At least one operation must be able to run")
            return try await withThrowingTaskGroup(of: (Int, Output).self) { group in
                var waiting = prerequisites.map(\.count)
                var ready = Heap(vertices.indices.filter { waiting[$0] == 0 }.map { Ready(chain: chain[$0], index: $0) })
                var outputs: [Vertex: Output] = [:]
                var running = 0
                while outputs.count < vertices.count {
                    while running < limit, let next = ready.popMax()?.index {
                        // An operation can ignore cancellation, but it must not release the ones that wait for it.
                        try Task.checkCancellation()
                        let vertex = vertices[next]
                        var inputs: [Vertex: Output] = [:]
                        for prerequisite in prerequisites[next] { inputs[vertices[prerequisite]] = outputs[vertices[prerequisite]] }
                        group.addTask { [inputs] in (next, try await operation(vertex, inputs)) }
                        running += 1
                    }
                    guard let (finished, output) = try await group.next() else { break }
                    running -= 1
                    outputs[vertices[finished]] = output
                    for successor in successors[finished] {
                        waiting[successor] -= 1
                        if waiting[successor] == 0 { ready.insert(Ready(chain: chain[successor], index: successor)) }
                    }
                }
                return outputs
            }
        }
    }
#endif
