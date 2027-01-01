import DequeModule

@inlinable
func emptyQueue<Element>() -> Deque<Element> {
    #if arch(wasm32)
        // The shared empty buffer in Swift Collections 1.7.8 calls _swift_stdlib_immortalize
        // with a different signature from the Swift 6.3.3 Wasm runtime. Allocate the first slot directly.
        Deque(minimumCapacity: 1)
    #else
        Deque()
    #endif
}
