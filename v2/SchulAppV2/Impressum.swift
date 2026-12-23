import SwiftUI

/// Impressum und Datenschutzhinweis (Einstellungen → Impressum & Datenschutz).
/// Gleicher Inhalt wie `impressum.html` im Repository und `Impressum.swift` im Schülerheft.
enum Impressum {
    static let name = "Manuel Krause"
    static let co = "c/o Johann-Peter-Wagner-Mittelschule Theres"
    static let strasse = "Alice-von-Swaine-Straße 12"
    static let ort = "97531 Theres"
    static let mail = "manu_krause@icloud.com"
}

struct ImpressumView: View {
    var body: some View {
        Form {
            Section {
                Text("\(Impressum.name)\n\(Impressum.co)\n\(Impressum.strasse)\n\(Impressum.ort)")
                if let url = URL(string: "mailto:\(Impressum.mail)") {
                    Link(Impressum.mail, destination: url)
                }
            } header: {
                Text("Angaben gemäß § 5 DDG")
            } footer: {
                Text("Verantwortlich für den Inhalt nach § 18 Abs. 2 MStV: \(Impressum.name), Anschrift wie oben.")
            }

            Section("Hinweise") {
                Text("Lehrerpult ist ein privates, nicht kommerzielles Projekt einer Lehrkraft und kein offizielles Angebot einer Schule, des Schulaufwandsträgers oder des Freistaats Bayern. Die Inhalte richten sich nach dem LehrplanPLUS Mittelschule; für Richtigkeit, Vollständigkeit und Aktualität wird keine Gewähr übernommen.")
                Text("Die App verlinkt auf Angebote Dritter (z. B. ByCS, Schulmanager Online, Dienstmail). Für deren Inhalte sind ausschließlich die jeweiligen Anbieter verantwortlich.")
            }

            Section("Datenschutz") {
                Text("Der Entwickler erhebt keine Daten. Es gibt kein eigenes Benutzerkonto, kein Tracking, keine Werbung und keine Analyse-Werkzeuge.")
                Text("Alle Daten liegen auf diesem Gerät und als verschlüsselte Sync-Datei (AES-256) in deinem persönlichen ByCS-Drive. Der Schlüssel entsteht aus deinem Sync-Passwort und verlässt das Gerät nicht.")
                Text("An das Schülerheft gehen nur Hausaufgaben und Probentermine der Klasse, keine Schülerdaten. Verbindungen bestehen nur zu Diensten, die du selbst nutzt: ByCS-Drive, Dienstmail, Schulmanager Online und selbst eingetragene Kalender-Abos.")
                Text("Für die Daten der Schülerinnen und Schüler bleibt die Schule verantwortlich. Nutze die App im Rahmen der Vorgaben deiner Schule.")
            }

            Section {} footer: {
                Text(Copyright.text).frame(maxWidth: .infinity).padding(.top, 12)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Impressum & Datenschutz")
    }
}
