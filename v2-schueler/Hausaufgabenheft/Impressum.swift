import SwiftUI

/// Impressum und Datenschutzhinweis (Einstellungen → Impressum & Datenschutz).
/// Gleicher Inhalt wie `impressum.html` im Repository und `Impressum.swift` im Lehrerpult.
enum Impressum {
    static let name = "Manuel Krause"
    static let co = "c/o Johann-Peter-Wagner-Mittelschule Theres"
    static let strasse = "Alice-von-Swaine-Straße 12"
    static let ort = "97531 Theres"
    static let mail = "manu_krause@icloud.com"
    static let copyright = "© Schülerheft · M. Krause"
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
                Text("Schülerheft ist ein privates, nicht kommerzielles Projekt einer Lehrkraft und kein offizielles Angebot einer Schule, des Schulaufwandsträgers oder des Freistaats Bayern. Für Richtigkeit, Vollständigkeit und Aktualität wird keine Gewähr übernommen. Maßgeblich sind die Angaben deiner Lehrkräfte im Unterricht.")
            }

            Section("Datenschutz") {
                Text("Die App braucht keinen Namen und kein eigenes Konto. Es gibt kein Tracking, keine Werbung und keine Analyse-Werkzeuge. Der Entwickler erhält keine Daten von dir.")
                Text("Die App liest Hausaufgaben und Probentermine deiner Klasse aus dem ByCS-Drive. Du meldest dich dafür auf der ByCS-Seite an; dein Passwort sieht die App nie.")
                Text("Was du abhakst oder selbst einträgst, bleibt nur auf diesem Gerät. Deine Lehrkräfte sehen das nicht.")
            }

            Section {} footer: {
                Text(Impressum.copyright).frame(maxWidth: .infinity).padding(.top, 12)
            }
        }
        .navigationTitle("Impressum & Datenschutz")
    }
}
