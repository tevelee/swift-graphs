#if canImport(SwiftUI)
    import CoreGraphics
    import SwiftUI
    import Testing

    /// The pixels of a view, one for each point.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    struct Picture {
        /// The colors that the tests draw with.
        enum Paint: CaseIterable {
            case red, green, blue, black

            var color: Color {
                switch self {
                    case .red: Color(.sRGB, red: 1, green: 0, blue: 0)
                    case .green: Color(.sRGB, red: 0, green: 1, blue: 0)
                    case .blue: Color(.sRGB, red: 0, green: 0, blue: 1)
                    case .black: Color(.sRGB, red: 0, green: 0, blue: 0)
                }
            }
        }

        let width: Int
        let height: Int
        private var bytes: [UInt8]

        @MainActor
        init(of view: some View) throws {
            try self.init(ImageRenderer(content: view))
        }

        @MainActor
        init(_ renderer: ImageRenderer<some View>) throws {
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            var drawing: CGContext?
            // The `cgImage` of a renderer comes from the GPU. The machines that test on macOS 15 have none that works, and Metal
            // stops the process there. This draws on the CPU.
            renderer.render { size, draw in
                drawing = CGContext(
                    data: nil,
                    width: Int(size.width.rounded(.up)),
                    height: Int(size.height.rounded(.up)),
                    bitsPerComponent: 8,
                    bytesPerRow: Int(size.width.rounded(.up)) * 4,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
                if let drawing { draw(drawing) }
            }
            let context = try #require(drawing)
            let pixels = try #require(context.data)
            width = context.width
            height = context.height
            bytes = [UInt8](UnsafeRawBufferPointer(start: pixels, count: width * height * 4))
        }

        /// The color at a point, or nil if nothing, or a mix of colors, is there.
        func paint(x: CGFloat, y: CGFloat) -> Paint? {
            guard x >= 0, y >= 0, Int(x) < width, Int(y) < height else { return nil }
            let start = (Int(y) * width + Int(x)) * 4
            let pixel = Array(bytes[start ..< start + 4])
            guard pixel[3] > 100 else { return nil }
            let bright = pixel[0 ..< 3].map { Int($0) * 255 / Int(pixel[3]) > 128 }
            switch bright {
                case [true, false, false]: return .red
                case [false, true, false]: return .green
                case [false, false, true]: return .blue
                case [false, false, false]: return .black
                default: return nil
            }
        }

        /// The smallest rectangle that contains every pixel of a color.
        func bounds(of paint: Paint) -> CGRect? {
            var bounds: CGRect?
            for y in 0 ..< height {
                for x in 0 ..< width where self.paint(x: CGFloat(x), y: CGFloat(y)) == paint {
                    let pixel = CGRect(x: x, y: y, width: 1, height: 1)
                    bounds = bounds?.union(pixel) ?? pixel
                }
            }
            return bounds
        }

        func contains(_ paint: Paint, in area: CGRect) -> Bool {
            stride(from: area.minY, to: area.maxY, by: 1).contains { y in
                stride(from: area.minX, to: area.maxX, by: 1).contains { x in self.paint(x: x, y: y) == paint }
            }
        }
    }
#endif
