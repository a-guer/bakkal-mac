//
//  AppliteApp.swift
//  Applite
//
//  Created by Milán Várady on 2022. 09. 24..
//

import Foundation
import SwiftUI

@main
struct AppliteApp: App {
    @NSApplicationDelegateAdaptor(ApplicationDelegate.self) var appDelegate

    @State var caskManager = CaskManager()
    
    @AppStorage(Preferences.colorSchemePreference) var colorSchemePreference
    
    var selectedColorScheme: ColorScheme? {
        switch colorSchemePreference {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(caskManager)
                .frame(minWidth: 970, minHeight: 520)
                .preferredColorScheme(selectedColorScheme)
                // Give the app delegate the live manager so it can stop running
                // tasks on quit. Direct reference — no `NSApp.delegate as?` cast
                // or timing fragility.
                .onAppear { appDelegate.caskManager = caskManager }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandsMenu(caskManager: caskManager)
        }
        
        Settings {
            SettingsView()
                .environment(caskManager)
                .preferredColorScheme(selectedColorScheme)
        }
        .windowResizability(.contentSize)
        
        WindowGroup("Terminal Output", for: String.self) { $errorString in
            ErrorWindowView(errorString: errorString ?? "N/a")
        }
        .defaultSize(width: 600, height: 400)

        // A window restored without its info shows nothing (no placeholder cask).
        WindowGroup("Cask Info", for: CaskAdditionalInfo.self) { $info in
            if let info {
                CaskInfoWindowView(info: info)
                    .environment(caskManager)
            }
        }
        .windowResizability(.contentSize)
    }
}
