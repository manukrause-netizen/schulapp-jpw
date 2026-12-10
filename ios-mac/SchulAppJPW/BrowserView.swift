import SwiftUI
import WebKit

/// Eine geöffnete Seite mit schlanker Leiste: Vor/Zurück, Name, Austeilen, Neu laden, Safari, Schließen.
struct BrowserView: View {
    @ObservedObject var model: BrowserModel
    /// Schließt diese Seite.
    let close: () -> Void
    /// Design „Module“ ohne sichtbare Seitenleiste: Knopf zurück zur Lehrer-App.
    var onHome: (() -> Void)? = nil
    /// Design „Module“: Leiste in der Schulfarbe der Lehrer-App (weiße Knöpfe).
    var tint: Color? = nil
    /// Design „Module“: Name des Moduls in der Leiste, z. B. „Schulmanager · Nachrichten“.
    var heading: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            bar
            if tint == nil { Divider() }
            WebViewContainer(webView: model.webView)
                .overlay(alignment: .top) { progressBar }
        }
    }

    private var bar: some View {
        HStack(spacing: 14) {
            if let onHome {
                iconButton("Zur SchulApp", "sidebar.left", disabled: false, action: onHome)
            }
            iconButton("Zurück", "chevron.backward", disabled: !model.canGoBack) { model.webView.goBack() }
                .keyboardShortcut("[", modifiers: .command)
            iconButton("Vor", "chevron.forward", disabled: !model.canGoForward) { model.webView.goForward() }
                .keyboardShortcut("]", modifiers: .command)
            titleView
                .frame(maxWidth: .infinity)
            if model.isDrive {
                if let tint {
                    Button { model.runAusteilen() } label: {
                        Label("Austeilen", systemImage: "square.and.arrow.up.on.square")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(.white, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Austeiltool öffnen: Schüler-Spaces anlegen, Dateien austeilen, prüfen")
                } else {
                    Button { model.runAusteilen() } label: {
                        Label("Austeilen", systemImage: "square.and.arrow.up.on.square")
                    }
                    .buttonStyle(.borderedProminent)
                    .help("Austeiltool öffnen: Schüler-Spaces anlegen, Dateien austeilen, prüfen")
                }
            }
            iconButton(model.isLoading ? "Stopp" : "Neu laden",
                       model.isLoading ? "xmark" : "arrow.clockwise", disabled: false) {
                if model.isLoading { model.webView.stopLoading() } else { model.webView.reload() }
            }
            .keyboardShortcut("r", modifiers: .command)
            iconButton("In Safari öffnen", "safari", disabled: false) { model.openCurrentPageInSafari() }
            iconButton("Schließen", "xmark.circle.fill", disabled: false, action: close)
                .keyboardShortcut("w", modifiers: .command)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, tint == nil ? 6 : 9)
        .foregroundStyle(tint == nil ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.white))
        .background {
            if let tint { tint.ignoresSafeArea(edges: .top) }
        }
    }

    @ViewBuilder private var titleView: some View {
        if let heading {
            HStack(spacing: 6) {
                Text(heading).fontWeight(.semibold)
                if !model.displayTitle.isEmpty, model.displayTitle != heading {
                    Text("·").opacity(0.6)
                    Text(model.displayTitle).opacity(0.8)
                }
            }
            .font(.subheadline)
            .foregroundStyle(tint == nil ? Color.secondary : Color.white)
            .lineLimit(1)
            .truncationMode(.tail)
        } else {
            Text(model.displayTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func iconButton(_ title: String, _ image: String, disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: image)
                .labelStyle(.iconOnly)
                .frame(minWidth: 30, minHeight: 30)
                .background {
                    if tint != nil { Circle().fill(.white.opacity(0.16)) }
                }
                .contentShape(Rectangle())
        }
        .disabled(disabled)
        .opacity(disabled && tint != nil ? 0.45 : 1)
        .help(title)
    }

    @ViewBuilder private var progressBar: some View {
        if model.isLoading {
            ProgressView(value: model.progress)
                .progressViewStyle(.linear)
        }
    }
}

/// Leiste oben, in jedem Modul sichtbar: SchulApp, alle Direktlinks des Schnellzugriffs als kleine
/// quadratische Symbole, dahinter sonstige offene Seiten. Ein Punkt darunter zeigt: Dienst ist geöffnet.
/// Tippen öffnet bzw. wechselt, gedrückt halten (Mac: Rechtsklick) bietet „Schließen“.
struct TabStrip: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                AppTile(label: "SchulApp", name: "SchulApp", isSelected: app.selected == nil, isOpen: false,
                        badge: nil, dot: false, onSelect: { app.showApp() }) {
                    Image("SchulAppLogo").resizable().scaledToFill()
                }
                .contextMenu {
                    Button("Lehrer-App neu laden") { app.mainWeb.reload() }
                    Button("Alle Dienste schließen", role: .destructive) { app.closeAll() }
                    Button("Gespeicherte Anmeldedaten löschen", role: .destructive) { CredentialStore.deleteAll() }
                    DesignPicker()
                }
                if !app.quickLinks.isEmpty {
                    Divider().frame(height: 30)
                }
                ForEach(app.quickLinks) { link in
                    if let tab = app.tab(for: link) {
                        OpenTile(model: tab, label: link.shortName, isSelected: app.selected === tab) { LinkIcon(link: link) }
                    } else {
                        AppTile(label: link.shortName, name: link.name, isSelected: false, isOpen: false, badge: nil, dot: false,
                                onSelect: { app.open(link) }) { LinkIcon(link: link) }
                    }
                }
                let others = app.otherTabs
                if !others.isEmpty {
                    Divider().frame(height: 30)
                    ForEach(others) { tab in
                        OpenTile(model: tab, label: tab.icon.name, isSelected: app.selected === tab) { PageIcon(model: tab) }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
        }
        .background(.bar)
    }
}

/// Symbol eines Direktlinks: Farbe aus dem Schnellzugriff, Bildzeichen oder Anfangsbuchstabe.
struct LinkIcon: View {
    let link: QuickLink
    var glyph: CGFloat = 13
    var body: some View {
        ZStack {
            link.color
            if let symbol = link.symbol {
                Image(systemName: symbol).font(.system(size: glyph, weight: .semibold))
            } else {
                Text(link.letter).font(.system(size: glyph + 1, weight: .bold))
            }
        }
        .foregroundStyle(.white)
    }
}

/// Symbol einer sonstigen offenen Seite.
struct PageIcon: View {
    @ObservedObject var model: BrowserModel
    var glyph: CGFloat = 13
    var body: some View {
        let icon = model.icon
        ZStack {
            icon.color
            Image(systemName: icon.symbol).font(.system(size: glyph, weight: .semibold))
        }
        .foregroundStyle(.white)
    }
}

/// Kachel eines geöffneten Dienstes mit Zähler und Kontextmenü.
private struct OpenTile<Icon: View>: View {
    @EnvironmentObject private var app: AppModel
    @ObservedObject var model: BrowserModel
    let label: String
    let isSelected: Bool
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        AppTile(label: label, name: model.displayTitle, isSelected: isSelected, isOpen: true, badge: model.unread,
                dot: model.hasActivity, onSelect: { app.select(model) }, content: icon)
            .contextMenu {
                Button("Neu laden") { model.webView.reload() }
                Button("In Safari öffnen") { model.openCurrentPageInSafari() }
                Button("Schließen", role: .destructive) { app.close(model) }
            }
    }
}

/// Kleines quadratisches App-Symbol mit rotem Zähler und Namen darunter. Ganz unten: Strich = angezeigt, Punkt = geöffnet.
private struct AppTile<Content: View>: View {
    /// Kurzer Name unter dem Symbol.
    let label: String
    /// Ausführlicher Name (Hinweis beim Darüberfahren, Bedienungshilfen).
    let name: String
    let isSelected: Bool
    let isOpen: Bool
    let badge: Int?
    let dot: Bool
    let onSelect: () -> Void
    @ViewBuilder let content: () -> Content

    private let size: CGFloat = 28
    static var tileWidth: CGFloat { 78 }

    var body: some View {
        VStack(spacing: 2) {
            content()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                                      lineWidth: isSelected ? 2 : 0.5)
                )
                .overlay(alignment: .topTrailing) { badgeView.offset(x: 6, y: -5) }
            Text(label)
                .font(.system(size: 9.5, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .truncationMode(.tail)
            Capsule()
                .fill(isSelected ? Color.accentColor : (isOpen ? Color.secondary : Color.clear))
                .frame(width: isSelected ? 12 : 4, height: 3)
        }
        .padding(.top, 3)
        // Feste Breite: alle Symbole stehen im gleichen Abstand, egal wie lang der Name ist.
        .frame(width: Self.tileWidth)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .help(name)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var badgeView: some View {
        if let badge {
            Text(badge > 99 ? "99+" : String(badge))
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 4)
                .frame(minWidth: 15, minHeight: 15)
                .background(Color.red, in: Capsule())
        } else if dot {
            Circle().fill(Color.red).frame(width: 9, height: 9)
        }
    }
}
