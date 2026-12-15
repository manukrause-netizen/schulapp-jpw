import Foundation

/// Ferien und Stundenzeiten der JPW-Mittelschule Theres (wie in Version 1, index.html: FERIEN und PERIODS).
/// Bei Änderungen beide Apps (Lehrer- und Schüler-App) anpassen.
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

    /// Erster Schultag des Schuljahres 2026/27 (nach den Sommerferien 3.8.–14.9.2026).
    static let beginn = Tag.parse("2026-09-15")
    static var ende: Date { ferien.last?.von ?? Tag.plus(beginn, 330) }

    /// Standard-Stundenzeiten (je 45 Minuten), Beginn 8:00, 8:45, 9:45, 10:30, 11:30, 12:15, 14:00, 14:45
    /// (13:00–14:00 Mittagspause).
    static let standardStunden: [(beginn: Int, ende: Int)] =
        ["08:00", "08:45", "09:45", "10:30", "11:30", "12:15", "14:00", "14:45"].map { (minuten($0), minuten($0) + 45) }

    /// Standard-Pausen.
    static let standardPausen: [Pause] = [
        Pause(name: "Pause", beginn: minuten("09:30"), ende: minuten("09:45")),
        Pause(name: "Pause", beginn: minuten("11:15"), ende: minuten("11:30")),
        Pause(name: "Mittagspause", beginn: minuten("13:00"), ende: minuten("14:00"))
    ]
    static var pausen: [Pause] = standardPausen

    /// Pausen, die nach Stunde `st` (vor der nächsten Stunde) liegen.
    static func pausen(nachStunde st: Int) -> [Pause] {
        guard st < stunden.count else { return [] }
        let nach = stunden[st].ende
        let vor = st + 1 < stunden.count ? stunden[st + 1].beginn : 24 * 60
        return pausen.filter { $0.beginn >= nach && $0.beginn < vor }.sorted { $0.beginn < $1.beginn }
    }

    /// Beginn und Ende der Stunden (Minuten seit Mitternacht). Die Lehrkraft kann sie beim Festlegen
    /// des Stundenplans anpassen; SyncStore übernimmt sie aus den Einstellungen der Sync-Datei.
    static var stunden: [(beginn: Int, ende: Int)] = standardStunden
    static func minuten(_ t: String) -> Int {
        let p = t.split(separator: ":").compactMap { Int($0) }
        return p[0] * 60 + p[1]
    }

    static func zeit(_ min: Int) -> String { String(format: "%d:%02d", min / 60, min % 60) }

    static func ferien(am tag: Date) -> Ferien? {
        let t = Tag.start(tag)
        return ferien.first { $0.von <= t && t <= $0.bis }
    }

    static func istSchultag(_ tag: Date) -> Bool {
        let wd = Tag.wochentag(tag)
        return (1...5).contains(wd) && ferien(am: tag) == nil
    }

    static func naechsteFerien(ab tag: Date = Date()) -> Ferien? {
        let t = Tag.start(tag)
        return ferien.first { $0.bis >= t }
    }

    /// Letzter Schultag vor `tag`.
    static func vorherigerSchultag(vor tag: Date) -> Date {
        var d = Tag.plus(Tag.start(tag), -1)
        for _ in 0..<60 where !istSchultag(d) { d = Tag.plus(d, -1) }
        return d
    }

    /// Nächster Schultag nach `tag`.
    static func naechsterSchultag(nach tag: Date) -> Date {
        var d = Tag.plus(tag, 1)
        for _ in 0..<60 where !istSchultag(d) { d = Tag.plus(d, 1) }
        return d
    }

    /// Schultage bis (ausschließlich) zum Datum.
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
    static func montag(_ d: Date) -> Date { plus(d, 1 - wochentag(d)) }
    static func gleich(_ a: Date, _ b: Date) -> Bool { cal.isDate(a, inSameDayAs: b) }
    static func minutenSeitMitternacht(_ d: Date = Date()) -> Int {
        let c = cal.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    static func parse(_ s: String) -> Date {
        let p = s.split(separator: "-").compactMap { Int($0) }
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

    static let wochentage = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag"]
    static let kurz = ["Mo", "Di", "Mi", "Do", "Fr"]

    /// „heute“, „morgen“, „Mi, 16.12.“
    static func relativ(_ d: Date) -> String {
        let heute = start(Date())
        if gleich(d, heute) { return "heute" }
        if gleich(d, plus(heute, 1)) { return "morgen" }
        if gleich(d, plus(heute, -1)) { return "gestern" }
        return d.formatted(.dateTime.weekday(.abbreviated).day().month(.twoDigits).locale(Locale(identifier: "de_DE")))
    }
}
