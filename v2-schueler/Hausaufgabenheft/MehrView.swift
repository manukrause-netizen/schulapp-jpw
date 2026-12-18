import SwiftUI

struct MehrView: View {
    @EnvironmentObject private var heft: Heft
    @EnvironmentObject private var drive: DriveZugang
    @Environment(\.abrufen) private var abrufen
    @State private var abmeldenFragen = false
    @AppStorage(SpruchArt.schluessel) private var spruchArt: SpruchArt = .sport
    @AppStorage(EinrichtungView.fertigKey) private var eingerichtet = true

    /// Name der Schule, wie ihn die Lehrkräfte in Lehrerpult eingetragen haben (aus den Klassen-Dateien).
    private var schule: String? {
        heft.daten.feeds.sorted { $0.key < $1.key }.lazy.compactMap { $0.value.schule }.first { !$0.isEmpty }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image("AppLogo").resizable().frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 12.6, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Schülerheft").font(.headline)
                        Text(schule ?? "Mein Hausaufgabenheft").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                LabeledContent("Klasse", value: heft.daten.klasse ?? "noch unbekannt")
                LabeledContent("ByCS-Konto") {
                    switch drive.zustand {
                    case .angemeldet: Text("angemeldet").foregroundStyle(Palette.salbei)
                    case .abgemeldet: Text("nicht angemeldet").foregroundStyle(Palette.terrakotta)
                    default: Text("wird geprüft …").foregroundStyle(.secondary)
                    }
                }
                if let d = heft.daten.letzterAbruf {
                    LabeledContent("Zuletzt geladen", value: d.formatted(.dateTime.weekday(.abbreviated).day().month().hour().minute()
                        .locale(Locale(identifier: "de_DE"))))
                }
                Button {
                    Task { await abrufen() }
                } label: {
                    HStack {
                        Label("Jetzt laden", systemImage: "arrow.clockwise")
                        if drive.laedt { Spacer(); ProgressView() }
                    }
                }
                .disabled(drive.laedt)
                if drive.zustand == .abgemeldet {
                    Button { drive.anmeldungZeigen = true } label: { Label("Mit ByCS anmelden", systemImage: "person.crop.circle") }
                } else if drive.zustand == .angemeldet {
                    Button(role: .destructive) { abmeldenFragen = true } label: {
                        Label("Abmelden", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
            } header: {
                Text("Hausaufgaben der Lehrkräfte")
            } footer: {
                Text("Deine Lehrkräfte legen Hausaufgaben und Probentermine im ByCS-Drive in den Ordner „Hausaufgaben \(heft.daten.klasse ?? "…")“. Die App liest sie mit deinem ByCS-Konto. Deine Häkchen, eigenen Einträge und To-dos bleiben nur auf diesem iPad.")
            }

            Section {
                Picker("Spruch des Tages", selection: $spruchArt) {
                    ForEach(SpruchArt.allCases) { a in Label(a.titel, systemImage: a.symbol).tag(a) }
                }
            } header: {
                Text("Startseite")
            } footer: {
                Text("Jeden Tag erscheint ein neuer Sportlerspruch oder Witz.")
            }

            Section("Ferien") {
                ForEach(Schuljahr.ferien.filter { $0.bis >= Tag.start(Date()) }) { f in
                    LabeledContent(f.name, value: f.von == f.bis ? Tag.kurz(f.von) : "\(Tag.kurz(f.von)) – \(Tag.kurz(f.bis))")
                }
            }

            Section {
                Button { eingerichtet = false } label: { Label("Einführung noch einmal ansehen", systemImage: "sparkles") }
                NavigationLink { ImpressumView() } label: { Label("Impressum & Datenschutz", systemImage: "info.circle") }
            } footer: {
                Text(Impressum.copyright).frame(maxWidth: .infinity).padding(.top, 24)
            }
        }
        .navigationTitle("Einstellungen")
        .confirmationDialog("Vom ByCS-Konto abmelden?", isPresented: $abmeldenFragen, titleVisibility: .visible) {
            Button("Abmelden", role: .destructive) { Task { await drive.abmelden() } }
        } message: {
            Text("Deine Einträge bleiben erhalten. Neue Hausaufgaben kommen erst wieder, wenn du dich anmeldest.")
        }
    }
}
