/// A writable field of records addressed by key in a dictionary or a caller-supplied property map.
///
/// Create the view with `withPropertyMap(for:default:_:)` on a dictionary or
/// `withPropertyMap(for:_:)` on a mutable property map of records.
public struct RecordFieldPropertyMap<Records, Key, Value>: MutablePropertyMap {
    @usableFromInline var records: Records
    @usableFromInline let read: (Records, Key) -> Value
    @usableFromInline let write: (inout Records, Key, Value) -> Void

    @inlinable
    internal init(records: consuming Records, read: @escaping (Records, Key) -> Value, write: @escaping (inout Records, Key, Value) -> Void) {
        self.records = records
        self.read = read
        self.write = write
    }

    /// Accesses the field of the record addressed by `key`.
    @inlinable
    public subscript(key: Key) -> Value {
        get { read(records, key) }
        set { write(&records, key, newValue) }
    }
}

extension Dictionary {
    /// Runs `body` with a writable map from dictionary keys to an element field.
    ///
    /// Reading a missing key reads the field of a temporary record made by `makeRecord`.
    /// The first write to a missing key inserts a record. The factory can be called for each
    /// missing read and again on insertion. Completed writes are retained if `body` throws.
    @inlinable
    public mutating func withPropertyMap<Field, Result>(
        for field: WritableKeyPath<Value, Field>,
        default makeRecord: @escaping (Key) -> Value,
        _ body: (inout RecordFieldPropertyMap<Self, Key, Field>) throws -> Result
    ) rethrows -> Result {
        var fields = RecordFieldPropertyMap<Self, Key, Field>(
            records: consume self,
            read: { records, key in records[key, default: makeRecord(key)][keyPath: field] },
            write: { records, key, value in records[key, default: makeRecord(key)][keyPath: field] = value }
        )
        defer { self = fields.records }
        return try body(&fields)
    }
}

extension MutablePropertyMap {
    /// Runs `body` with a writable view of one field in this map's records.
    ///
    /// The underlying map supplies and addresses the records. Completed writes are retained if `body` throws.
    @_disfavoredOverload  // Preserve the collection overload for types that also conform to MutableCollection.
    @inlinable
    public mutating func withPropertyMap<Field, Result>(
        for field: WritableKeyPath<Value, Field>,
        _ body: (inout RecordFieldPropertyMap<Self, Key, Field>) throws -> Result
    ) rethrows -> Result {
        var fields = RecordFieldPropertyMap<Self, Key, Field>(
            records: consume self,
            read: { records, key in records[key][keyPath: field] },
            write: { records, key, value in records[key][keyPath: field] = value }
        )
        defer { self = fields.records }
        return try body(&fields)
    }
}
