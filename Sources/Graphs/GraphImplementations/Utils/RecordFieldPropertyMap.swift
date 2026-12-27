/// A writable field of records addressed by key in a dictionary or a caller-supplied property map.
///
/// Create the view with `withPropertyMap(for:default:_:)` on a dictionary or
/// `withPropertyMap(for:_:)` on a mutable property map of records.
public struct RecordFieldPropertyMap<Records, Key, Value>: MutablePropertyMap {
    @usableFromInline var records: Records
    @usableFromInline let read: (Records, Key) -> Value
    @usableFromInline let write: (inout Records, Key, Value) -> Void
    @usableFromInline let beginEdit: (Records, Key) -> (value: Value, finish: (inout Records, Value) -> Void)

    @inlinable
    internal init<Record>(
        records: consuming Records,
        field: WritableKeyPath<Record, Value>,
        read: @escaping (Records, Key) -> Record,
        write: @escaping (inout Records, Key, Record) -> Void
    ) {
        self.records = records
        self.read = { records, key in read(records, key)[keyPath: field] }
        self.write = { records, key, value in
            var record = read(records, key)
            record[keyPath: field] = value
            write(&records, key, record)
        }
        // Keep the record that supplied the field. A second lookup can
        // construct a different default, even for the same key.
        self.beginEdit = { records, key in
            var record = read(records, key)
            return (
                record[keyPath: field],
                { records, value in
                    record[keyPath: field] = value
                    write(&records, key, record)
                }
            )
        }
    }

    /// Accesses the field of the record addressed by `key`.
    @inlinable
    public subscript(key: Key) -> Value {
        get { read(records, key) }
        set { write(&records, key, newValue) }
        _modify {
            var edit = beginEdit(records, key)
            defer { edit.finish(&records, edit.value) }
            yield &edit.value
        }
    }
}

extension Dictionary {
    /// Runs `body` with a writable map from dictionary keys to an element field.
    ///
    /// Reading a missing key reads the field of a temporary record made by `makeRecord`.
    /// The first write inserts a record. An in-place edit such as `counts[key] += 1`
    /// creates a missing record once and updates that same record. Completed writes
    /// are retained if `body` throws.
    @inlinable
    public mutating func withPropertyMap<Field, Result>(
        for field: WritableKeyPath<Value, Field>,
        default makeRecord: @escaping (Key) -> Value,
        _ body: (inout RecordFieldPropertyMap<Self, Key, Field>) throws -> Result
    ) rethrows -> Result {
        var fields = RecordFieldPropertyMap<Self, Key, Field>(
            records: consume self,
            field: field,
            read: { records, key in records[key, default: makeRecord(key)] },
            write: { records, key, record in records[key] = record }
        )
        defer { self = fields.records }
        return try body(&fields)
    }
}

extension MutablePropertyMap {
    /// Runs `body` with a writable view of one field in this map's records.
    ///
    /// An in-place edit reads one record and writes it back with the updated field.
    /// Completed writes are retained if `body` throws.
    @_disfavoredOverload  // Preserve the collection overload for types that also conform to MutableCollection.
    @inlinable
    public mutating func withPropertyMap<Field, Result>(
        for field: WritableKeyPath<Value, Field>,
        _ body: (inout RecordFieldPropertyMap<Self, Key, Field>) throws -> Result
    ) rethrows -> Result {
        var fields = RecordFieldPropertyMap<Self, Key, Field>(
            records: consume self,
            field: field,
            read: { records, key in records[key] },
            write: { records, key, record in records[key] = record }
        )
        defer { self = fields.records }
        return try body(&fields)
    }
}
