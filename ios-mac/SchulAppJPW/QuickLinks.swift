import SwiftUI

/// Ein Direktlink aus dem Schnellzugriff der Lehrer-App (inkl. eigener Links und geänderter Adressen).
struct QuickLink: Identifiable, Equatable {
    let id: String
    let name: String
    let url: URL
    let colorHex: String
    /// Kurzbeschreibung aus dem Schnellzugriff (z. B. „Meine Dateien“) – für die Widgets.
    var subtitle: String = ""

    var color: Color { Color(hexString: colorHex) }

    /// SF-Symbol passend zum Schnellzugriff; eigene Links zeigen den Anfangsbuchstaben.
    var symbol: String? {
        switch id {
        case "sm": return "doc.text.fill"
        case "dash": return "house.fill"
        case "drive": return "folder.fill"
        case "mail": return "envelope.fill"
        case "messenger": return "bubble.left.and.bubble.right.fill"
        case "ais": return "sparkles"
        case "lernplattform": return "book.fill"
        case "pdf": return "doc.richtext.fill"
        case "lernaufgaben": return "book.closed.fill"
        case "edoop": return "rosette"
        default: return nil
        }
    }

    /// Kurzer Name unter dem Symbol in der Leiste.
    var shortName: String {
        switch id {
        case "sm": return "Schulmanager"
        case "dash": return "ByCS-Dashboard"
        case "drive": return "ByCS-Drive"
        case "mail": return "ByCS-Mail"
        case "messenger": return "ByCS-Messenger"
        case "ais": return "AIS.chat"
        case "lernplattform": return "ByCS-Lernplattform"
        case "pdf": return "PDF"
        case "lernaufgaben": return "ByCS-Lernaufgaben"
        case "edoop": return "edoop"
        default: return name
        }
    }

    var letter: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased() }

    /// Liest die Direktlinks so aus der Lehrer-App, wie sie im Schnellzugriff erscheinen.
    /// Liefert null, solange die App noch gesperrt bzw. nicht geladen ist.
    static let readScript = """
    (function(){try{
      if (typeof QL_DEF === 'undefined' || typeof S === 'undefined') return null;
      var out = [];
      QL_DEF.filter(function(q){ return !q.off; }).forEach(function(q){
        var u = q.id === 'sm' ? smUrl() : qlUrl(q.id);
        if (u) out.push({id: q.id, n: q.n, s: q.s || '', c: q.c, u: String(u)});
      });
      (S.qlcustom || []).forEach(function(q, i){
        if (q && q.u) out.push({id: 'own' + i, n: q.n || '', s: '', c: QL_OWN_C[i % QL_OWN_C.length], u: q.u});
      });
      return JSON.stringify(out);
    } catch (e) { return null; }})()
    """

    static func parse(_ value: Any?) -> [QuickLink]? {
        guard let json = value as? String, let data = json.data(using: .utf8),
              let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        return list.compactMap { item in
            guard let id = item["id"] as? String, let u = item["u"] as? String,
                  let url = URL(string: u.trimmingCharacters(in: .whitespaces)) else { return nil }
            return QuickLink(id: id, name: item["n"] as? String ?? "", url: url, colorHex: item["c"] as? String ?? "#8e8e93",
                             subtitle: item["s"] as? String ?? "")
        }
    }
}

extension Color {
    init(hexString: String) {
        var s = hexString.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        self.init(hex: UInt32(s, radix: 16) ?? 0x8e8e93)
    }
}
