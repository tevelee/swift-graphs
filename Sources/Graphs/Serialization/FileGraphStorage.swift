#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation

    // The format, version 1. Every number is little-endian, and every section starts at a multiple of eight bytes.
    //
    //   0    signature (8 bytes). It has a byte above 127 and both kinds of line ending, so a transfer as text damages it.
    //   8    version (UInt64)
    //   16   vertex count V (UInt64, below 2^32)
    //   24   edge count E (UInt64, below 2^32)
    //   32   type of the edge values (8 ASCII bytes, padded with zeros)
    //   40   offset and size in bytes of each section (2 x UInt64), in the order of `Section`
    //
    // Readers find a section by its entry. Another section can follow the known ones without a new version.
    // Any other change needs a new version, and readers have to keep accepting the older ones.

    /// The parts of a saved graph.
    @usableFromInline
    enum FileGraphSection: Int, CaseIterable {
        /// V + 1 numbers (UInt32). The edges that leave vertex `v` are at the positions `offsets[v] ..< offsets[v + 1]`.
        case outgoingOffsets
        /// For each edge, its source (UInt32).
        case sources
        /// For each edge, its destination (UInt32).
        case destinations
        /// V + 1 numbers (UInt32), like the outgoing ones, for the next section.
        case incomingOffsets
        /// The positions of the edges that enter each vertex (UInt32).
        case incomingEdges
        /// For each edge, its value. Empty for the type `None`.
        case values
        /// V + 1 numbers (UInt64). The key of vertex `v` is at the bytes `offsets[v] ..< offsets[v + 1]` of the next section.
        case keyOffsets
        /// The keys as UTF-8 text.
        case keys
        /// The vertices in ascending order of their keys (UInt32).
        case keyOrder
    }

    /// The bytes of a saved graph. They never change, so any number of tasks can read them.
    @usableFromInline
    final class FileGraphStorage: @unchecked Sendable {
        static let signature: [UInt8] = [0x89, 0x53, 0x47, 0x46, 0x0D, 0x0A, 0x1A, 0x0A]
        static let version: UInt64 = 1
        static let headerSize = 40 + FileGraphSection.allCases.count * 16

        // An `NSData` keeps its bytes at one address for as long as it lives.
        private let data: NSData
        @usableFromInline let base: UnsafeRawPointer
        @usableFromInline let vertexCount: Int
        @usableFromInline let edgeCount: Int
        private let keyByteCount: Int

        @usableFromInline let outgoingOffsets: Int
        @usableFromInline let sources: Int
        @usableFromInline let destinations: Int
        @usableFromInline let incomingOffsets: Int
        @usableFromInline let incomingEdges: Int
        @usableFromInline let values: Int
        private let keyOffsets: Int
        private let keys: Int
        private let keyOrder: Int

        static func width<Value: FileGraphValue>(of _: Value.Type) -> Int {
            Value.self == Never.self ? 0 : MemoryLayout<Value.FileBits>.size
        }

        init(contentsOf url: URL, valueType: String, valueWidth: Int) throws {
            // Some systems cannot map an empty file.
            let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber
            guard size?.intValue != 0 else { throw SerializationError.invalidFormat("the file is not a saved graph") }
            let data = try NSData(contentsOf: url, options: .alwaysMapped)
            let base = data.bytes
            let count = data.length
            guard count >= Self.signature.count, Self.signature.indices.allSatisfy({ base.load(fromByteOffset: $0, as: UInt8.self) == Self.signature[$0] })
            else { throw SerializationError.invalidFormat("the file is not a saved graph") }
            guard count >= Self.headerSize else { throw SerializationError.invalidFormat("the file is incomplete") }

            func number(at offset: Int) -> UInt64 { UInt64(littleEndian: base.load(fromByteOffset: offset, as: UInt64.self)) }
            guard number(at: 8) == Self.version else {
                throw SerializationError.invalidFormat("the file has version \(number(at: 8)), and this version of the library reads \(Self.version)")
            }
            let name = (32 ..< 40).map { base.load(fromByteOffset: $0, as: UInt8.self) }.prefix { $0 != 0 }
            let savedType = String(bytes: name, encoding: .ascii) ?? "unknown"
            guard savedType == valueType else {
                throw SerializationError.invalidFormat("the edges have values of type \(savedType), not \(valueType)")
            }
            guard number(at: 16) < 1 << 32, number(at: 24) < 1 << 32 else { throw SerializationError.invalidFormat("the graph is too large") }
            let vertexCount = Int(number(at: 16))
            let edgeCount = Int(number(at: 24))

            func section(_ section: FileGraphSection, count elements: Int?, width: Int = 1) throws -> (offset: Int, size: Int) {
                let entry = 40 + section.rawValue * 16
                guard let offset = Int(exactly: number(at: entry)), let size = Int(exactly: number(at: entry + 8)),
                    offset.isMultiple(of: 8), offset <= count, size <= count - offset, elements.map({ $0 * width == size }) ?? true
                else { throw SerializationError.invalidFormat("the file is incomplete or damaged") }
                return (offset, size)
            }
            outgoingOffsets = try section(.outgoingOffsets, count: vertexCount + 1, width: 4).offset
            sources = try section(.sources, count: edgeCount, width: 4).offset
            destinations = try section(.destinations, count: edgeCount, width: 4).offset
            incomingOffsets = try section(.incomingOffsets, count: vertexCount + 1, width: 4).offset
            incomingEdges = try section(.incomingEdges, count: edgeCount, width: 4).offset
            values = try section(.values, count: edgeCount, width: valueWidth).offset
            keyOffsets = try section(.keyOffsets, count: vertexCount + 1, width: 8).offset
            (keys, keyByteCount) = try section(.keys, count: nil)
            keyOrder = try section(.keyOrder, count: vertexCount, width: 4).offset

            self.data = data
            self.base = base
            self.vertexCount = vertexCount
            self.edgeCount = edgeCount
        }
    }

    // MARK: - Reading

    // The size of every section was checked. What a section says about another one was not, so each read checks that.
    extension FileGraphStorage {
        @usableFromInline enum Endpoint { case sources, destinations }
        @usableFromInline enum Rows { case outgoingOffsets, incomingOffsets }

        @inlinable
        func number(at offset: Int, _ index: Int) -> Int {
            withExtendedLifetime(self) {
                Int(UInt32(littleEndian: base.load(fromByteOffset: offset &+ index &* 4, as: UInt32.self)))
            }
        }

        /// The positions of a vertex's edges. Empty for a vertex of another graph that this one does not have.
        @inlinable
        func row(of vertex: Int, in rows: Rows) -> Range<Int> {
            guard vertex < vertexCount else { return 0 ..< 0 }
            let offsets = rows == .outgoingOffsets ? outgoingOffsets : incomingOffsets
            let start = number(at: offsets, vertex)
            let end = number(at: offsets, vertex + 1)
            precondition(start <= end && end <= edgeCount, "The saved graph is damaged")
            return start ..< end
        }

        /// The source or destination of an edge below `edgeCount`.
        @inlinable
        func vertex(in endpoint: Endpoint, at edge: Int) -> Int {
            let vertex = number(at: endpoint == .sources ? sources : destinations, edge)
            precondition(vertex < vertexCount, "The saved graph is damaged")
            return vertex
        }

        @inlinable
        func incomingEdge(at index: Int) -> Int {
            let edge = number(at: incomingEdges, index)
            precondition(edge < edgeCount, "The saved graph is damaged")
            return edge
        }

        @inlinable
        func bits<Bits: FixedWidthInteger>(at edge: Int) -> Bits {
            withExtendedLifetime(self) {
                Bits(littleEndian: base.load(fromByteOffset: values &+ edge &* MemoryLayout<Bits>.size, as: Bits.self))
            }
        }

        /// The key of a vertex below `vertexCount`, or nil if it is damaged.
        func key(at vertex: Int) -> String? {
            withExtendedLifetime(self) {
                let start = UInt64(littleEndian: base.load(fromByteOffset: keyOffsets + vertex * 8, as: UInt64.self))
                let end = UInt64(littleEndian: base.load(fromByteOffset: keyOffsets + vertex * 8 + 8, as: UInt64.self))
                guard start <= end, end <= UInt64(keyByteCount) else { return nil }
                return String(bytes: UnsafeRawBufferPointer(start: base + keys + Int(start), count: Int(end - start)), encoding: .utf8)
            }
        }

        // Compare strings rather than bytes. Two spellings of the same character are equal strings, and equal keys.
        func position(ofKey key: String) -> Int? {
            var low = 0
            var high = vertexCount
            while low < high {
                let middle = low + (high - low) / 2
                let vertex = number(at: keyOrder, middle)
                guard vertex < vertexCount, let candidate = self.key(at: vertex) else { preconditionFailure("The saved graph is damaged") }
                if candidate == key { return vertex }
                if candidate < key {
                    low = middle + 1
                } else {
                    high = middle
                }
            }
            return nil
        }
    }

    // MARK: - Verification

    extension FileGraphStorage {
        func verifyStructure() throws {
            try verifyRows(at: outgoingOffsets) { vertex, edge in number(at: sources, edge) == vertex }
            // Each edge has to be in the row of its destination, so this also finds a destination that does not exist.
            var seen = [Bool](repeating: false, count: edgeCount)
            try verifyRows(at: incomingOffsets) { vertex, index in
                let edge = number(at: incomingEdges, index)
                guard edge < edgeCount, !seen[edge] else { return false }
                seen[edge] = true
                return number(at: destinations, edge) == vertex
            }
        }

        private func verifyRows(at offsets: Int, entry isValid: (_ vertex: Int, _ index: Int) -> Bool) throws {
            var end = number(at: offsets, 0)
            guard end == 0 else { throw SerializationError.invalidFormat("the first edge is missing") }
            for vertex in 0 ..< vertexCount {
                let start = end
                end = number(at: offsets, vertex + 1)
                guard start <= end, end <= edgeCount, (start ..< end).allSatisfy({ isValid(vertex, $0) }) else {
                    throw SerializationError.invalidFormat("the edges of vertex \(vertex) are damaged")
                }
            }
            guard end == edgeCount else { throw SerializationError.invalidFormat("the last edge is missing") }
        }

        func verifyKeys(_ isValid: (String) -> Bool) throws {
            for vertex in 0 ..< vertexCount {
                guard let key = key(at: vertex) else { throw SerializationError.invalidFormat("the key of vertex \(vertex) is damaged") }
                guard isValid(key) else { throw SerializationError.invalidFormat("the key '\(key)' of vertex \(vertex) has the wrong type") }
            }
            var previous: String?
            for index in 0 ..< vertexCount {
                let vertex = number(at: keyOrder, index)
                // Ascending keys are all different, so no vertex is missing from the order.
                guard vertex < vertexCount, let key = key(at: vertex), previous.map({ $0 < key }) ?? true else {
                    throw SerializationError.invalidFormat("the order of the keys is damaged")
                }
                previous = key
            }
        }
    }
#endif
