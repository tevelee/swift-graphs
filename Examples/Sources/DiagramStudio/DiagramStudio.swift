import AppKit
import DiagramGallery
import SwiftUI

@main
struct DiagramStudio: App {
    var body: some Scene {
        WindowGroup("Diagram Studio") {
            StudioWindow()
                .frame(minWidth: 970, minHeight: 610)
                .onAppear {
                    NSApplication.shared.setActivationPolicy(.regular)
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 1240, height: 800)
    }
}
