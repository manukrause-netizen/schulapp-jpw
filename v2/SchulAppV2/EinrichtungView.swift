import SwiftUI
import UniformTypeIdentifiers

/// Einmalige Einrichtung: Ordner im ByCS-Drive wählen und Sync-Passwort festlegen.
struct EinrichtungView: View {
    @EnvironmentObject private var store: SyncStore
    @State private var ordner: URL?
    @State private var vorhanden = false
    @State private var pruefe = false
    @State private var waehlen = false
    @State private var passwort = ""
    @State private var wiederholung = ""
    @State private var laeuft = false
    @State private var fehler: String?

    private var passwortOK: Bool {
        vorhanden ? !passwort.isEmpty : (passwort.count >= 8 && passwort == wiederholung)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Image("SchulAppLogo").resizable().scaledToFit().frame(height: 56)
                        Text("Willkommen in der SchulApp").font(.title2.bold())
                        Text("Deine Daten liegen verschlüsselt in deinem persönlichen ByCS-Drive. So hast du auf iPad und Mac denselben Stand, und niemand außer dir kann sie lesen.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    Button { waehlen = true } label: {
                        Label(ordner?.lastPathComponent ?? "Ordner im ByCS-Drive wählen …", systemImage: "folder")
                    }
                    if pruefe { ProgressView("Ordner wird geprüft …") }
                    else if ordner != nil {
                        Label(vorhanden ? "Hier liegt schon eine Sync-Datei. Die App übernimmt diese Daten."
                                        : "Hier wird eine neue Sync-Datei angelegt.",
                              systemImage: vorhanden ? "checkmark.circle" : "plus.circle")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("1 · Ordner")
                } footer: {
                    #if os(macOS)
                    Text("Wähle einen Ordner im ByCS-Drive-Ordner des ownCloud-Programms, z. B. „bycsdrive/Persönlich/SchulApp“. Auf allen Geräten denselben Ordner wählen.")
                    #else
                    Text("Wähle in der Dateien-App unter „ByCS Drive“ einen Ordner, z. B. „Persönlich/SchulApp“. Dafür muss die App „ByCS Drive“ installiert und angemeldet sein. Auf allen Geräten denselben Ordner wählen.")
                    #endif
                }

                Section {
                    SecureField(vorhanden ? "Sync-Passwort" : "Neues Sync-Passwort (mind. 8 Zeichen)", text: $passwort)
                        #if os(iOS)
                        .textContentType(vorhanden ? .password : .newPassword)
                        #endif
                    if !vorhanden {
                        SecureField("Sync-Passwort wiederholen", text: $wiederholung)
                            #if os(iOS)
                            .textContentType(.newPassword)
                            #endif
                    }
                } header: {
                    Text("2 · Sync-Passwort")
                } footer: {
                    Text(vorhanden
                         ? "Das Passwort, das du auf deinem anderen Gerät festgelegt hast."
                         : "Damit wird die Datei verschlüsselt. Ohne dieses Passwort kann niemand die Daten öffnen, auch du nicht. Bitte gut merken; es wird nur im Schlüsselbund dieses Geräts gespeichert.")
                }

                Section {
                    Button {
                        Task { await einrichten() }
                    } label: {
                        HStack {
                            Text("Einrichten")
                            Spacer()
                            if laeuft { ProgressView().controlSize(.small) }
                        }
                    }
                    .disabled(ordner == nil || !passwortOK || laeuft || pruefe)
                    if let fehler {
                        Label(fehler, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Einrichtung")
            .fileImporter(isPresented: $waehlen, allowedContentTypes: [.folder]) { result in
                guard case .success(let url) = result else { return }
                ordner = url
                fehler = nil
                pruefe = true
                Task {
                    vorhanden = await SyncStore.hatSyncDatei(in: url)
                    pruefe = false
                }
            }
        }
        .frame(maxWidth: 640)
    }

    private func einrichten() async {
        guard let ordner else { return }
        laeuft = true
        defer { laeuft = false }
        do {
            try await store.einrichten(ordner: ordner, passwort: passwort)
        } catch {
            fehler = error.localizedDescription
        }
    }
}
