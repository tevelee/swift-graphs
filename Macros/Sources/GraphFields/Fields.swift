/// Declares a typed vertex property in an extension of VertexPropertyValues.
/// Supply an explicit type and a default initializer.
@attached(peer, names: prefixed(GraphKey_))
@attached(accessor)
public macro VertexField() = #externalMacro(module: "FieldMacros", type: "VertexFieldMacro")

/// Declares a typed edge property in an extension of EdgePropertyValues.
/// Supply an explicit type and a default initializer.
@attached(peer, names: prefixed(GraphKey_))
@attached(accessor)
public macro EdgeField() = #externalMacro(module: "FieldMacros", type: "EdgeFieldMacro")
