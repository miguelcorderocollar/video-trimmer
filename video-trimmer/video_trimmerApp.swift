//
//  video_trimmerApp.swift
//  video-trimmer
//
//  Created by Miguel Cordero Collar on 26.02.26.
//

import SwiftUI

@main
struct video_trimmerApp: App {
    var body: some Scene {
        WindowGroup("Simplest Video Trimmer") {
            ContentView()
        }
        .commands {
            AppCommands()
        }
    }
}

struct AppCommands: Commands {
    @FocusedValue(\.focusSearch) var focusSearch
    @FocusedValue(\.importVideos) var importVideos
    @FocusedValue(\.setDefaultFolder) var setDefaultFolder
    @FocusedValue(\.reloadLibrary) var reloadLibrary
    @FocusedValue(\.exportTrim) var exportTrim

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Import Videos...") { importVideos?() }
                .keyboardShortcut("o")
                .disabled(importVideos == nil)

            Button("Set Default Folder...") { setDefaultFolder?() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(setDefaultFolder == nil)

            Divider()
        }

        CommandGroup(after: .textEditing) {
            Button("Filter Library") { focusSearch?() }
                .keyboardShortcut("k")
                .disabled(focusSearch == nil)
        }

        CommandGroup(after: .toolbar) {
            Button("Reload Library") { reloadLibrary?() }
                .keyboardShortcut("r")
                .disabled(reloadLibrary == nil)

            Divider()

            Button("Export") { exportTrim?() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(exportTrim == nil)
        }
    }
}
