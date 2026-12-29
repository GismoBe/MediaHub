import SwiftUI

struct OpenSubtitlesLoginView: View {
    @State private var apiKey = OpenSubtitlesAccount.read("apiKey")
    @State private var username = UserDefaults.standard.string(forKey: "osUsername") ?? ""
    @State private var password = ""
    @State private var signedIn = OpenSubtitlesAccount.isSignedIn
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("OPENSUBTITLES ACCOUNT"))
                .font(.title3.weight(.heavy).italic())
            Text(tr("Sign in with your opensubtitles.com account."))
                .font(.caption)
                .opacity(0.8)
            if signedIn {
                Text("✓ " + username).font(.headline)
                Button(tr("Sign out")) {
                    OpenSubtitlesAccount.signOut()
                    signedIn = false
                }
            } else {
                if OpenSubtitlesAccount.appKey.isEmpty {
                    SecureField("API key", text: $apiKey)
                }
                TextField(tr("Username"), text: $username)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                SecureField(tr("Password"), text: $password)
                Button(tr("Sign in")) {
                    Task {
                        UserDefaults.standard.set(username, forKey: "osUsername")
                        signedIn = await OpenSubtitlesAccount.signIn(apiKey: apiKey, username: username, password: password)
                        message = signedIn ? "" : tr("Sign in failed. Check your details and API key.")
                        password = ""
                    }
                }
                if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.orange) }
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: 800, alignment: .leading)
    }
}
