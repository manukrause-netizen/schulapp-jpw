import SwiftUI
import UniformTypeIdentifiers

struct SyncTestView: View {
    @StateObject private var test = SyncTest()
    @AppStorage("v2.webdavURL") private var webdavURL = "https://7743.drive.bycs.de/remote.php/webdav/"
    @AppStorage("v2.user") private var user = ""
    @State private var password = Keychain.get("webdav")
    @State private var syncPassword = ""
    @State private var pickFolder = false
    @State private var filesLog: [String] = []
    @State private var filesWriteOnly = false

    private var host: String { URL(string: webdavURL)?.host ?? "7743.drive.bycs.de" }

    var body: some View {
        Form {
            Section {
                Text("Dieser Test prüft, ob die SchulApp ihre Sync-Datei in deinem persönlichen ByCS-Drive speichern kann. Er legt nur eine Testdatei mit erfundenen Daten an und löscht sie danach wieder.")
                    .font(.callout).foregroundStyle(.secondary)
            }

            Section("1 · Server erkennen (ohne Anmeldung)") {
                Button {
                    Task { await test.runProbe(host: host) }
                } label: { Label("Server von \(host) abfragen", systemImage: "network") }
                .disabled(test.running)
                ForEach(test.probe) { p in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(p.path) · \(p.status.map(String.init) ?? "keine Antwort")").font(.callout.monospaced())
                        Text(p.summary).font(.caption).foregroundStyle(.secondary).lineLimit(4).textSelection(.enabled)
                    }
                }
            }

            Section {
                TextField("WebDAV-Adresse", text: $webdavURL)
                    .textContentType(.URL).autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never).keyboardType(.URL)
                    #endif
                TextField("Benutzername (ByCS)", text: $user)
                    .textContentType(.username).autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                SecureField("App-Passwort / App-Token", text: $password)
                SecureField("Sync-Passwort (frei wählbar, nur für den Test)", text: $syncPassword)
                Button {
                    Keychain.set(password, for: "webdav")
                    Task { await test.run(base: webdavURL, user: user, password: password, syncPassword: syncPassword) }
                } label: { Label("WebDAV-Test starten", systemImage: "checkmark.icloud") }
                .disabled(test.running || user.isEmpty || password.isEmpty || syncPassword.isEmpty)
                ForEach(test.steps) { s in
                    HStack(alignment: .top, spacing: 10) {
                        icon(s.state).frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.title)
                            if !s.detail.isEmpty {
                                Text(s.detail).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                            }
                        }
                    }
                }
            } header: {
                Text("2 · WebDAV mit App-Passwort")
            } footer: {
                Text("Die WebDAV-Adresse und ein App-Passwort findest du, falls angeboten, im ByCS-Drive im Browser unter deinem Profil bzw. in den Einstellungen. Das App-Passwort wird nur im Schlüsselbund dieses Geräts gespeichert.")
            }

            Section {
                Button { filesWriteOnly = false; pickFolder = true } label: {
                    Label("Ordner wählen und testen", systemImage: "folder")
                }
                Button { filesWriteOnly = true; pickFolder = true } label: {
                    Label("Nur Testdatei schreiben (zum Nachsehen im Browser)", systemImage: "square.and.arrow.down")
                }
                .disabled(syncPassword.isEmpty)
                ForEach(filesLog, id: \.self) { Text($0).font(.callout).textSelection(.enabled) }
            } header: {
                Text("3 · Ersatzweg über die Dateien-App")
            } footer: {
                Text("Auf dem iPad den Speicherort „ByCS-Drive“ wählen, falls die ByCS-Drive-App dort erscheint. Erst Sync-Passwort oben eintragen.")
            }
            .disabled(syncPassword.isEmpty)

            if !test.steps.isEmpty || !test.probe.isEmpty || !filesLog.isEmpty {
                Section {
                    ShareLink(item: test.report + filesLog.joined(separator: "\n")) {
                        Label("Ergebnis teilen", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sync-Test ByCS-Drive")
        .fileImporter(isPresented: $pickFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url):
                filesLog = filesWriteOnly
                    ? [FilesTest.writeOnly(folder: url, syncPassword: syncPassword)]
                    : FilesTest.run(folder: url, syncPassword: syncPassword)
            case .failure(let e):
                filesLog = ["✗ \(e.localizedDescription)"]
            }
        }
    }

    @ViewBuilder private func icon(_ s: SyncTest.Step.State) -> some View {
        switch s {
        case .running: ProgressView().controlSize(.small)
        case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .warn: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        case .fail: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        }
    }
}
