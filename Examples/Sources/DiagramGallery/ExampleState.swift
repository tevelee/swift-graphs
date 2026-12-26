#if os(macOS)
    import SwiftUI

    /// A snapshot renders the initial value. The same view in the gallery can edit it.
    @available(macOS 13, *)
    struct ExampleState<Value, Content: View>: View {
        @State private var value: Value
        private let content: (Binding<Value>) -> Content

        init(_ value: Value, @ViewBuilder content: @escaping (Binding<Value>) -> Content) {
            _value = State(initialValue: value)
            self.content = content
        }

        var body: some View { content($value) }
    }
#endif
