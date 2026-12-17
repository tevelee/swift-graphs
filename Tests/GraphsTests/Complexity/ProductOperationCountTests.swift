import Graphs
import Testing

struct ProductOperationCountTests {
    // Regression budget. Once either row is known empty, the product is empty,
    // even if the other factor can keep generating incidences indefinitely.
    @Test(arguments: [1, 2, 128])
    func emptyRightRowStopsTensorProduct(size: Int) {
        let left = GraphFamily.parallel.make(size: size).graph
        let right = CountedGraph(vertices: 1, arcs: [])
        let product = left.tensorProduct(with: right)
        #expect(Array(product.outgoingEdges(of: .init(0, 0))).isEmpty)
        #expect(Array(product.incomingEdges(of: .init(1, 0))).isEmpty)
        #expect(left.sequences.first?.pulls == 1)
        #expect(left.incomingSequences.first?.pulls == 1)
        #expect(right.sequences.first?.consumedOnce == true)
        #expect(right.incomingSequences.first?.consumedOnce == true)
        #expect(left.localOnly && right.localOnly)
    }

    // A non-collection row must be buffered only as far as the prefix requested.
    @Test(arguments: [1, 8, 32])
    func tensorReplaysOnlyConsumedIncidences(size: Int) {
        let left = GraphFamily.parallel.make(size: size).graph
        let right = GraphFamily.star.make(size: size).graph
        let product = left.tensorProduct(with: right)
        var row = product.outgoingEdges(of: .init(0, 0)).makeIterator()
        let first = row.next()
        #expect(first?.destination == .init(1, 1))
        #expect(left.edgePulls == 1 && right.edgePulls == 1)
        var count = 1
        while let edge = row.next() {
            #expect(edge.destination == .init(1, count % size + 1))
            count += 1
        }
        #expect(count == size * size)
        #expect(left.edgePulls == size && right.edgePulls == size)
        #expect(right.sequences.first?.consumedOnce == true)
        #expect(left.localOnly && right.localOnly)
    }
}

extension ProductOperationCountTests {
    @Test(arguments: [1, 2, 128])
    func strongProductStopsItsTensorPhase(size: Int) {
        let left = GraphFamily.parallel.make(size: size).graph
        let right = CountedGraph(vertices: 1, arcs: [])
        let product = left.strongProduct(with: right)
        #expect(Array(product.outgoingEdges(of: .init(0, 0))).count == size)
        #expect(Array(product.incomingEdges(of: .init(1, 0))).count == size)
        // The Cartesian phase consumes the left row. Allow one probe in the tensor phase.
        let outgoing = left.sequences.reduce(0) { $0 + $1.pulls }
        let incoming = left.incomingSequences.reduce(0) { $0 + $1.pulls }
        #expect(outgoing <= size + 2)
        #expect(incoming <= size + 2)
    }
}
