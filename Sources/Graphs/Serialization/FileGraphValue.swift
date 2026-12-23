#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    /// An edge value that a ``FileGraph`` can read straight from its file.
    ///
    /// Every such value takes the same space, so the graph finds the value of any edge without reading the others. Integers, `Float`
    /// and `Double` conform. So can an enum with an integer raw value, without further code:
    ///
    /// ```swift
    /// enum Surface: UInt8, FileGraphValue { case paved, gravel, sand }
    /// ```
    ///
    /// To keep several numbers on an edge, pack them into the raw value of a `RawRepresentable` struct, such as a `UInt64`.
    public protocol FileGraphValue {
        /// The integer that holds the value in the file.
        associatedtype FileBits: FixedWidthInteger

        /// The name of the type in the file, at most eight ASCII characters. Opening a file as another type reports both names.
        static var fileType: String { get }

        /// The value as an integer.
        var fileBits: FileBits { get }

        /// Creates the value from an integer, or returns nil if no value has these bits.
        init?(fileBits: FileBits)
    }

    extension FileGraphValue where Self: FixedWidthInteger, FileBits == Self {
        @inlinable public static var fileType: String { "\(isSigned ? "Int" : "UInt")\(bitWidth)" }
        @inlinable public var fileBits: Self { self }
        @inlinable public init?(fileBits: Self) { self = fileBits }
    }

    extension Int8: FileGraphValue {}
    extension Int16: FileGraphValue {}
    extension Int32: FileGraphValue {}
    extension Int64: FileGraphValue {}
    extension UInt8: FileGraphValue {}
    extension UInt16: FileGraphValue {}
    extension UInt32: FileGraphValue {}
    extension UInt64: FileGraphValue {}

    /// Takes 64 bits in the file on every platform.
    extension Int: FileGraphValue {
        @inlinable public static var fileType: String { Int64.fileType }
        @inlinable public var fileBits: Int64 { Int64(self) }
        @inlinable public init?(fileBits: Int64) { self.init(exactly: fileBits) }
    }

    /// Takes 64 bits in the file on every platform.
    extension UInt: FileGraphValue {
        @inlinable public static var fileType: String { UInt64.fileType }
        @inlinable public var fileBits: UInt64 { UInt64(self) }
        @inlinable public init?(fileBits: UInt64) { self.init(exactly: fileBits) }
    }

    extension Float: FileGraphValue {
        @inlinable public static var fileType: String { "Float" }
        @inlinable public var fileBits: UInt32 { bitPattern }
        @inlinable public init?(fileBits: UInt32) { self.init(bitPattern: fileBits) }
    }

    extension Double: FileGraphValue {
        @inlinable public static var fileType: String { "Double" }
        @inlinable public var fileBits: UInt64 { bitPattern }
        @inlinable public init?(fileBits: UInt64) { self.init(bitPattern: fileBits) }
    }

    extension FileGraphValue where Self: RawRepresentable, RawValue: FileGraphValue, FileBits == RawValue.FileBits {
        @inlinable public static var fileType: String { RawValue.fileType }
        @inlinable public var fileBits: RawValue.FileBits { rawValue.fileBits }
        @inlinable
        public init?(fileBits: RawValue.FileBits) {
            guard let rawValue = RawValue(fileBits: fileBits) else { return nil }
            self.init(rawValue: rawValue)
        }
    }

    /// Marks a file whose edges have no value, as in `FileGraph<String, Never>`.
    extension Never: FileGraphValue {
        public static var fileType: String { "None" }
        public var fileBits: UInt8 { switch self {} }
        public init?(fileBits: UInt8) { nil }
    }

    extension CostDefinition where Cost == Never {
        /// Saves a graph without edge values: `try links.save(to: url, value: .none)`.
        public static var none: Self {
            .init { _, _ in preconditionFailure("An edge without a value has nothing to read") }
        }
    }
#endif
