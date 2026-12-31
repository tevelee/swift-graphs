#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ProductMembershipTests {
        private final class Job: Hashable {
            var comparisons = 0
            var cancel = false
            static func == (lhs: Job, rhs: Job) -> Bool {
                lhs.comparisons += 1
                if lhs.cancel || rhs.cancel { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs === rhs
            }
            func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
        }

        @Test func membershipComparesAtMostOnePassOverEachFactor() {
            let jobs = (0 ..< 64).map { _ in Job() }
            let factor = LazyIncidenceGraph { (_: Job) -> [Job] in [] }.withVertices(jobs)
            func check<G: VertexListGraph & IncidenceGraph>(_ product: G) where G.VertexDescriptor == Pair<Job, Job> {
                let last = Pair(jobs[63], jobs[63])
                for job in jobs { job.comparisons = 0 }
                #expect(product.contains(vertex: last))
                let comparisons = jobs.reduce(0) { $0 + $1.comparisons }
                #expect(comparisons <= 2 * jobs.count)
                #expect(!product.contains(vertex: Pair(Job(), jobs[0])))
                #expect(!product.contains(vertex: Pair(jobs[0], Job())))
                var checked = 0
                let visible = product.filterVertices { pair in
                    checked += 1
                    return pair.first !== jobs[63]
                }
                #expect(!visible.contains(vertex: last))
                #expect(checked == 1)
            }
            check(factor.cartesianProduct(with: factor))
            check(factor.tensorProduct(with: factor))
            check(factor.strongProduct(with: factor))
            check(factor.lexicographicProduct(with: factor))
        }

        @Test func cancellationDuringTheMatchingComparisonDiscardsTheAnswer() async {
            await Task {
                let job = Job()
                let factor = LazyIncidenceGraph { (_: Job) -> [Job] in [] }.withVertices([job])
                let completed = try? factor.withTaskCancellation { view in
                    let vertices = factor.cartesianProduct(with: view).vertices()
                    job.cancel = true
                    #expect(!vertices.contains(Pair(job, job)))
                    return true
                }
                #expect(completed == nil)
                #expect(job.comparisons == 1)
            }.value
        }
    }
#endif
