//
//  GeneralSettingsView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

/// Notifications and the Homebrew location.
struct GeneralSettingsView: View {
    @AppStorage(Preferences.notificationSuccess) var notificationOnSuccess
    @AppStorage(Preferences.notificationFailure) var notificationOnFailure

    var body: some View {
        Form {
            Section("Bildirimler") {
                Toggle("Başarılı yükleme ve güncellemeler", isOn: $notificationOnSuccess)
                Toggle("Başarısız yükleme ve güncellemeler", isOn: $notificationOnFailure)
            }

            BrewSettingsView()
        }
        .formStyle(.grouped)
    }
}
