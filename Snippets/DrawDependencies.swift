import Graphs

let modules = InlineGraph(edges: [
    ("App", "Profile"), ("App", "Feed"), ("App", "Settings"), ("Profile", "Images"), ("Profile", "Network"),
    ("Feed", "Player"), ("Feed", "Network"), ("Player", "Images"), ("Images", "Storage"), ("Settings", "Storage"),
    ("Network", "Core"), ("Storage", "Core"), ("App", "Core"), ("Storage", "Profile"),
])
let drawing = modules.layeredDrawing(spacing: 24, layerSpacing: 72) { Double($0.count * 9 + 20) }

var svg = #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="-8 -24 \#(drawing.width + 16) \#(drawing.height + 48)">"#
for route in drawing.routes {
    guard let start = route.points.first else { continue }
    var line = "M \(start.x) \(start.y)"
    for (a, b) in zip(route.points, route.points.dropFirst()) {
        let middle = (a.y + b.y) / 2
        line += " C \(a.x) \(middle) \(b.x) \(middle) \(b.x) \(b.y)"
    }
    // An edge that closes a cycle is worth a warning.
    svg += #"<path d="\#(line)" fill="none" stroke="\#(route.isReversed ? "crimson" : "gray")"/>"#
}
for (module, center) in drawing.positions {
    let width = Double(module.count * 9 + 20)
    svg += #"<rect x="\#(center.x - width / 2)" y="\#(center.y - 16)" width="\#(width)" height="32" rx="8" fill="lavender" stroke="gray"/>"#
    svg += #"<text x="\#(center.x)" y="\#(center.y + 5)" text-anchor="middle" font-family="sans-serif" font-size="15">\#(module)</text>"#
}
print(svg + "</svg>")
// snippet.hide
precondition(drawing.layers.first == ["App"])
precondition(drawing.routes.filter(\.isReversed).map(\.edge) == [.init(source: "Storage", destination: "Profile")])
