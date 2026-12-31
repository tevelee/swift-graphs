#if os(macOS) && compiler(>=6.2) && !RELEASED_0_12_0
    import GraphsSwiftUI
    import SwiftUI
#endif

#if os(macOS) && compiler(>=6.2)
    @MainActor
#endif
func diagramArrowheads() {
    #if os(macOS) && compiler(>=6.2) && !RELEASED_0_12_0
        let original: Set<GraphArrowhead> = [.filled, .open, .chevron, .diamond, .circle, .none]
        precondition(original.isSubset(of: GraphArrowhead.allCases))
        for shape in GraphArrowhead.allCases {
            switch shape {
                case .none: _ = EmptyView().graphArrowhead(.none)
                default: _ = EmptyView().graphArrowhead(shape, size: 12, inset: 3)
            }
        }
        print("Verified swiftUIArrowheads()")
    #endif
    print("Verified \(#function)")
}
