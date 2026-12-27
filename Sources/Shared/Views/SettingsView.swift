import SwiftUI

struct SettingsView: View {
    @AppStorage("defaultVideoPlayer") private var defaultPlayerRaw: String = VideoPlayerType.aetherEngine.rawValue

    var body: some View {
        Form {
            Section {
                Picker("Standaard videospeler", selection: $defaultPlayerRaw) {
                    ForEach(VideoPlayerType.allCases) { player in
                        Text(player.rawValue).tag(player.rawValue)
                    }
                }
                #if os(tvOS)
                .pickerStyle(.inline)
                #endif
            } header: {
                Text("Afspelen")
            } footer: {
                Text("Elke film of serie wordt direct afgespeeld met deze gekozen speler. Je hoeft dit niet per titel opnieuw te kiezen.")
            }
        }
        .navigationTitle("Settings")
    }
}
