#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    /// An edge value that a ``PackedGraph`` can read straight from its bytes.
    ///
    /// Every such value takes the same space, so the graph finds the value of any edge without reading the others. Integers, `Float`
    /// and `Double` conform. So can an enum with an integer raw value, without further code:
    ///
    /// ```swift
    /// enum Surface: UInt8, PackedGraphValue { case paved, gravel, sand }
    /// ```
    ///
    /// To keep several numbers on an edge, pack them into the raw value of a `RawRepresentable` struct, such as a `UInt64`.
    public protocol PackedGraphValue {
        /// The integer that holds the value.
        associatedtype PackedBits: FixedWidthInteger

        /// The name of the type, at most eight ASCII characters. Reading the data as another type reports both names.
        static var packedType: String { get }

        /// The value as an integer.
        var packedBits: PackedBits { get }

        /// Creates the value from an integer, or returns nil if no value has these bits.
        init?(packedBits: PackedBits)
    }

    extension PackedGraphValue where Self: FixedWidthInteger, PackedBits == Self {
        @inlinable public static var packedType: String { "\(isSigned ? "Int" : "UInt")\(bitWidth)" }
        @inlinable public var packedBits: Self { self }
        @inlinable public init?(packedBits: Self) { self = packedBits }
    }

    extension Int8: PackedGraphValue {}
    extension Int16: PackedGraphValue {}
    extension Int32: PackedGraphValue {}
    extension Int64: PackedGraphValue {}
    extension UInt8: PackedGraphValue {}
    extension UInt16: PackedGraphValue {}
    extension UInt32: PackedGraphValue {}
    extension UInt64: PackedGraphValue {}

    /// Takes 64 bits on every platform, so that data can move between them.
    extension Int: PackedGraphValue {
        @inlinable public static var packedType: String { Int64.packedType }
        @inlinable public var packedBits: Int64 { Int64(self) }
        @inlinable public init?(packedBits: Int64) { self.init(exactly: packedBits) }
    }

    /// Takes 64 bits on every platform, so that data can move between them.
    extension UInt: PackedGraphValue {
        @inlinable public static var packedType: String { UInt64.packedType }
        @inlinable public var packedBits: UInt64 { UInt64(self) }
        @inlinable public init?(packedBits: UInt64) { self.init(exactly: packedBits) }
    }

    extension Float: PackedGraphValue {
        @inlinable public static var packedType: String { "Float" }
        @inlinable public var packedBits: UInt32 { bitPattern }
        @inlinable public init?(packedBits: UInt32) { self.init(bitPattern: packedBits) }
    }

    extension Double: PackedGraphValue {
        @inlinable public static var packedType: String { "Double" }
        @inlinable public var packedBits: UInt64 { bitPattern }
        @inlinable public init?(packedBits: UInt64) { self.init(bitPattern: packedBits) }
    }

    extension PackedGraphValue where Self: RawRepresentable, RawValue: PackedGraphValue, PackedBits == RawValue.PackedBits {
        @inlinable public static var packedType: String { RawValue.packedType }
        @inlinable public var packedBits: RawValue.PackedBits { rawValue.packedBits }
        @inlinable
        public init?(packedBits: RawValue.PackedBits) {
            guard let rawValue = RawValue(packedBits: packedBits) else { return nil }
            self.init(rawValue: rawValue)
        }
    }

    /// Marks a graph whose edges have no value, as in `PackedGraph<String, Never>`.
    extension Never: PackedGraphValue {
        public static var packedType: String { "None" }
        public var packedBits: UInt8 { switch self {} }
        public init?(packedBits: UInt8) { nil }
    }

    extension CostDefinition where Cost == Never {
        /// Packs a graph without edge values: `try links.packed(value: .none)`.
        public static var none: Self {
            .init { _, _ in preconditionFailure("An edge without a value has nothing to read") }
        }
    }
#endif
