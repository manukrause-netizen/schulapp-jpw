import Foundation

/// Ferien der JPW-Mittelschule Theres, gleiche Liste wie in der Lehrer-App (v2/SchulAppV2/Schuljahr.swift)
/// und in Version 1 (FERIEN). Bei Änderungen alle Apps anpassen.
enum Schuljahr {
    struct Ferien: Identifiable {
        let name: String
        let von: Date
        let bis: Date
        var id: String { name + Tag.iso(von) }
    }

    static let ferien: [Ferien] = [
        ("Herbstferien", "2026-11-02", "2026-11-06"),
        ("Buß- und Bettag", "2026-11-18", "2026-11-18"),
        ("Weihnachtsferien", "2026-12-24", "2027-01-08"),
        ("Frühjahrsferien", "2027-02-08", "2027-02-12"),
        ("Osterferien", "2027-03-22", "2027-04-02"),
        ("Pfingstferien", "2027-05-18", "2027-05-28"),
        ("Sommerferien", "2027-08-02", "2027-09-13")
    ].map { Ferien(name: $0.0, von: Tag.parse($0.1), bis: Tag.parse($0.2)) }

    static func ferien(am tag: Date) -> Ferien? {
        let t = Tag.start(tag)
        return ferien.first { $0.von <= t && t <= $0.bis }
    }

    static func istSchultag(_ tag: Date) -> Bool {
        (1...5).contains(Tag.wochentag(tag)) && ferien(am: tag) == nil
    }

    /// Nächste Ferien, die heute noch nicht vorbei sind (laufende Ferien eingeschlossen).
    static func naechsteFerien(ab tag: Date = Date()) -> Ferien? {
        let t = Tag.start(tag)
        return ferien.first { $0.bis >= t }
    }

    /// Nächster Schultag nach `tag`.
    static func naechsterSchultag(nach tag: Date) -> Date {
        var d = Tag.plus(tag, 1)
        for _ in 0..<60 where !istSchultag(d) { d = Tag.plus(d, 1) }
        return d
    }

    /// Verbleibende Schultage bis zum Datum (heute mitgezählt, Wochenenden und Ferien nicht),
    /// wie `schultageBis()` in Version 1.
    static func schultage(bis ziel: Date, ab start: Date = Date()) -> Int {
        var n = 0
        var d = Tag.start(start)
        while d < Tag.start(ziel) {
            if istSchultag(d) { n += 1 }
            d = Tag.plus(d, 1)
        }
        return n
    }
}

/// Kalenderhilfen: Tage immer als Mitternacht in der lokalen Zeitzone.
enum Tag {
    static var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "de_DE")
        c.firstWeekday = 2
        return c
    }()

    static func start(_ d: Date) -> Date { cal.startOfDay(for: d) }
    static func plus(_ d: Date, _ tage: Int) -> Date { cal.date(byAdding: .day, value: tage, to: start(d)) ?? d }
    /// Mo = 1 … So = 7
    static func wochentag(_ d: Date) -> Int { (cal.component(.weekday, from: d) + 5) % 7 + 1 }
    static func gleich(_ a: Date, _ b: Date) -> Bool { cal.isDate(a, inSameDayAs: b) }
    static func tage(bis d: Date) -> Int { cal.dateComponents([.day], from: start(Date()), to: start(d)).day ?? 0 }

    static func parse(_ s: String) -> Date {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return Date() }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) ?? Date()
    }

    /// „2026-12-15“ oder „20261215“ → Datum; sonst nil.
    static func lesen(_ s: String) -> Date? {
        let z = s.filter(\.isNumber)
        guard z.count == 8, let j = Int(z.prefix(4)), let m = Int(z.dropFirst(4).prefix(2)), let t = Int(z.suffix(2)) else { return nil }
        return cal.date(from: DateComponents(year: j, month: m, day: t))
    }

    static func iso(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// „heute“, „morgen“, „Mi, 16.12.“
    static func relativ(_ d: Date) -> String {
        let heute = start(Date())
        if gleich(d, heute) { return "heute" }
        if gleich(d, plus(heute, 1)) { return "morgen" }
        if gleich(d, plus(heute, -1)) { return "gestern" }
        return kurz(d)
    }

    static func kurz(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).day().month(.twoDigits).locale(Locale(identifier: "de_DE")))
    }

    static func lang(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE")))
    }
}
