//
//  RugbyAppApp.swift
//  RugbyApp
//
//  Created by marcel on 18.11.2026.
//

import SwiftUI
import FirebaseCore

@main
struct RugbyAppApp: App {
    init() {
        FirebaseApp.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
