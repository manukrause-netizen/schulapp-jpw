import SwiftUI

/// Umschaltbare Darstellung der App. „Klassisch“ ist das bisherige Design mit Leiste oben.
enum AppDesign: String, CaseIterable, Identifiable {
    /// Jeder Direktlink ist ein Modul in der Seitenleiste der Lehrer-App (Standard).
    case modules = "module"
    case modern = "neu"
    case classic = "klassisch"

    static let key = "SchulAppDesign"
    static let standard = AppDesign.modules
    static var current: AppDesign {
        AppDesign(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? standard
    }
    var id: String { rawValue }
    var title: String {
        switch self {
        case .modules: return "Module (Direktlinks in der Seitenleiste)"
        case .modern: return "Dock und Widgets"
        case .classic: return "Klassisch (Leiste oben)"
        }
    }
}

/// Auswahl der Darstellung – im Kontextmenü des SchulApp-Symbols und auf dem Mac im Menü „Darstellung“.
struct DesignPicker: View {
    @AppStorage(AppDesign.key) private var design = AppDesign.standard.rawValue

    var body: some View {
        Picker("Design", selection: $design) {
            ForEach(AppDesign.allCases) { Text($0.title).tag($0.rawValue) }
        }
    }
}

// MARK: - Neues Design

/// Neues Design: Lehrer-App im ganzen Fenster, Direktlinks in einem schwebenden Glas-Dock unten.
/// Ein Dienst öffnet sich als schwebendes Fenster über der App; geschlossene Fenster bleiben geladen.
/// Der Knopf „Widgets“ blendet alle Dienste als Widgets ein (mit Zählern für Mail und Messenger).
struct ModernView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ZStack {
            WebViewContainer(webView: app.mainWeb.webView)
                .disabled(app.selected != nil || app.showWidgets)
                #if os(iOS)
                .ignoresSafeArea(.container, edges: [.horizontal])
                #endif

            if app.selected != nil || app.showWidgets {
                Rectangle()
                    .fill(.black.opacity(app.showWidgets ? 0.30 : 0.22))
                    .background(.ultraThinMaterial.opacity(app.showWidgets ? 1 : 0.5))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { dismissOverlay() }
                    .transition(.opacity)
            }

            FloatingPanels()

            if app.showWidgets {
                WidgetBoard()
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GlassDock()
                .padding(.bottom, 8)
                .padding(.top, 6)
                .frame(maxWidth: .infinity)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: app.selected?.id)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: app.showWidgets)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: app.panelExpanded)
        .background {
            // Esc schließt Fenster bzw. Widgets.
            Button("Schließen") { dismissOverlay() }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .disabled(app.selected == nil && !app.showWidgets)
        }
    }

    private func dismissOverlay() {
        if app.showWidgets { app.showWidgets = false } else { app.showApp() }
    }
}

/// Alle geöffneten Dienste; nur der ausgewählte ist sichtbar, die anderen bleiben im Hintergrund geladen.
private struct FloatingPanels: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        GeometryReader { geo in
            let expanded = app.panelExpanded
            let inset: CGFloat = expanded ? 8 : max(16, min(geo.size.width, geo.size.height) * 0.05)
            ZStack {
                ForEach(app.tabs) { tab in
                    let visible = app.selected === tab && !app.showWidgets
                    PanelView(model: tab)
                        .frame(maxWidth: expanded ? .infinity : 1100, maxHeight: .infinity)
                        .padding(inset)
                        .opacity(visible ? 1 : 0)
                        .scaleEffect(visible ? 1 : 0.97)
                        .allowsHitTesting(visible)
                        .disabled(!visible)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// Schwebendes Fenster eines Dienstes mit Glas-Leiste.
private struct PanelView: View {
    @EnvironmentObject private var app: AppModel
    @ObservedObject var model: BrowserModel

    private let radius: CGFloat = 20

    var body: some View {
        VStack(spacing: 0) {
            bar
            Divider()
            WebViewContainer(webView: model.webView)
                .overlay(alignment: .top) {
                    if model.isLoading { ProgressView(value: model.progress).progressViewStyle(.linear) }
                }
        }
        .background(Color.panelBackground)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.primary.opacity(0.10), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.28), radius: 30, y: 14)
    }

    private var bar: some View {
        HStack(spacing: 10) {
            CircleButton("Fenster ausblenden (bleibt geöffnet)", "xmark") { app.showApp() }
            PageIcon(model: model, glyph: 12)
                .frame(width: 24, height: 24)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text(model.icon.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(model.displayTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 8)
            CircleButton("Zurück", "chevron.backward", disabled: !model.canGoBack) { model.webView.goBack() }
                .keyboardShortcut("[", modifiers: .command)
            CircleButton("Vor", "chevron.forward", disabled: !model.canGoForward) { model.webView.goForward() }
                .keyboardShortcut("]", modifiers: .command)
            CircleButton(model.isLoading ? "Stopp" : "Neu laden", model.isLoading ? "xmark.circle" : "arrow.clockwise") {
                if model.isLoading { model.webView.stopLoading() } else { model.webView.reload() }
            }
            .keyboardShortcut("r", modifiers: .command)
            if model.isDrive {
                Button { model.runAusteilen() } label: {
                    Label("Austeilen", systemImage: "square.and.arrow.up.on.square")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12).frame(height: 30)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: Capsule())
                }
                .buttonStyle(.plain)
                .help("Austeiltool öffnen: Schüler-Spaces anlegen, Dateien austeilen, prüfen")
            }
            CircleButton(app.panelExpanded ? "Verkleinern" : "Vergrößern",
                         app.panelExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") {
                app.panelExpanded.toggle()
            }
            Menu {
                Button("In Safari öffnen") { model.openCurrentPageInSafari() }
                Button("Dienst schließen", role: .destructive) { app.close(model) }
            } label: {
                Image(systemName: "ellipsis").frame(width: 30, height: 30).contentShape(Circle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .background(Color.primary.opacity(0.06), in: Circle())
            .fixedSize()
            // ⌘W schließt den Dienst ganz.
            Button("Dienst schließen") { app.close(model) }
                .keyboardShortcut("w", modifiers: .command)
                .frame(width: 0, height: 0).opacity(0)
        }
        .padding(.horizontal, 12)
        .frame(height: 50)
        .background(.bar)
    }
}

/// Runder Glas-Knopf mit SF-Symbol.
private struct CircleButton: View {
    let title: String
    let image: String
    var disabled = false
    let action: () -> Void

    init(_ title: String, _ image: String, disabled: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.image = image; self.disabled = disabled; self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 30, height: 30)
                .background(Color.primary.opacity(0.06), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
        .help(title)
        .accessibilityLabel(title)
    }
}

// MARK: Dock

/// Schwebendes Glas-Dock: SchulApp, Direktlinks, sonstige offene Seiten und der Knopf „Widgets“.
private struct GlassDock: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        // Passt das Dock nicht in die Breite (iPhone), lässt es sich seitlich schieben.
        ViewThatFits(in: .horizontal) {
            row.glassCapsule(cornerRadius: 24)
            ScrollView(.horizontal, showsIndicators: false) { row }
                .glassCapsule(cornerRadius: 24)
        }
        .padding(.horizontal, 10)
    }

    private var row: some View {
            HStack(alignment: .top, spacing: 2) {
                DockItem(label: "SchulApp", name: "SchulApp", isSelected: app.selected == nil && !app.showWidgets,
                         isOpen: true, badge: nil, dot: false, onSelect: { app.showWidgets = false; app.showApp() }) {
                    Image("SchulAppLogo").resizable().scaledToFill()
                }
                .contextMenu {
                    Button("Lehrer-App neu laden") { app.mainWeb.reload() }
                    Button("Alle Dienste schließen", role: .destructive) { app.closeAll() }
                    Button("Gespeicherte Anmeldedaten löschen", role: .destructive) { CredentialStore.deleteAll() }
                    DesignPicker()
                }
                DockSeparator()
                ForEach(app.quickLinks) { link in
                    if let tab = app.tab(for: link) {
                        OpenDockItem(model: tab, label: link.shortName) { LinkIcon(link: link, glyph: 18) }
                    } else {
                        DockItem(label: link.shortName, name: link.name, isSelected: false, isOpen: false,
                                 badge: nil, dot: false, onSelect: { app.open(link) }) { LinkIcon(link: link, glyph: 18) }
                    }
                }
                let others = app.otherTabs
                if !others.isEmpty {
                    DockSeparator()
                    ForEach(others) { tab in
                        OpenDockItem(model: tab, label: tab.icon.name) { PageIcon(model: tab, glyph: 18) }
                    }
                }
                DockSeparator()
                DockItem(label: "Widgets", name: "Alle Dienste als Widgets", isSelected: app.showWidgets, isOpen: false,
                         badge: nil, dot: false, onSelect: { app.showWidgets.toggle() }) {
                    ZStack {
                        Color.primary.opacity(0.08)
                        Image(systemName: "square.grid.2x2.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.75))
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
    }
}

private struct DockSeparator: View {
    var body: some View {
        Rectangle().fill(.primary.opacity(0.15)).frame(width: 1, height: 40).padding(.horizontal, 4).padding(.top, 2)
    }
}

private struct OpenDockItem<Icon: View>: View {
    @EnvironmentObject private var app: AppModel
    @ObservedObject var model: BrowserModel
    let label: String
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        DockItem(label: label, name: model.displayTitle, isSelected: app.selected === model && !app.showWidgets,
                 isOpen: true, badge: model.unread, dot: model.hasActivity,
                 onSelect: {
                     app.showWidgets = false
                     if app.selected === model { app.showApp() } else { app.select(model) }
                 }, content: icon)
            .contextMenu {
                Button("Neu laden") { model.webView.reload() }
                Button("In Safari öffnen") { model.openCurrentPageInSafari() }
                Button("Schließen", role: .destructive) { app.close(model) }
            }
    }
}

/// App-Symbol im Dock: 40 pt, Name darunter, Punkt = geöffnet, rote Zahl = ungelesen.
private struct DockItem<Content: View>: View {
    let label: String
    let name: String
    let isSelected: Bool
    let isOpen: Bool
    let badge: Int?
    let dot: Bool
    let onSelect: () -> Void
    @ViewBuilder let content: () -> Content

    private let size: CGFloat = 40
    @State private var hover = false

    var body: some View {
        VStack(spacing: 3) {
            content()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                        .strokeBorder(isSelected ? Color.white : Color.primary.opacity(0.08), lineWidth: isSelected ? 2.5 : 0.5)
                )
                .shadow(color: .black.opacity(isSelected ? 0.25 : 0.12), radius: isSelected ? 5 : 2, y: 1)
                .overlay(alignment: .topTrailing) { BadgeView(badge: badge, dot: dot).offset(x: 6, y: -5) }
                .scaleEffect(hover ? 1.08 : 1)
            Text(label)
                .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(.primary.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Circle()
                .fill(isOpen ? Color.primary.opacity(0.7) : .clear)
                .frame(width: 4, height: 4)
        }
        .frame(width: 80)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        #if os(macOS)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
        #endif
        .help(name)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct BadgeView: View {
    let badge: Int?
    let dot: Bool
    var body: some View {
        if let badge {
            Text(badge > 99 ? "99+" : String(badge))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .frame(minWidth: 19, minHeight: 19)
                .background(Color.red, in: Capsule())
                .overlay(Capsule().strokeBorder(.white, lineWidth: 1.5))
        } else if dot {
            Circle().fill(Color.red).frame(width: 12, height: 12)
                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
        }
    }
}

// MARK: Widgets

/// Übersicht aller Dienste als Widgets, wie früher das Dashboard. Tippen öffnet den Dienst als schwebendes Fenster.
private struct WidgetBoard: View {
    @EnvironmentObject private var app: AppModel

    private let columns = [GridItem(.adaptive(minimum: 200, maximum: 320), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Dienste").font(.largeTitle.bold()).foregroundStyle(.white)
                    Spacer()
                    Button { app.showWidgets = false } label: {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .glassCapsule(cornerRadius: 17)
                    .help("Widgets schließen")
                }
                let big = app.quickLinks.filter { $0.id == "mail" || $0.id == "messenger" }
                if !big.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16)], spacing: 16) {
                        ForEach(big) { WidgetCard(link: $0, large: true) }
                    }
                }
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(app.quickLinks.filter { $0.id != "mail" && $0.id != "messenger" }) { WidgetCard(link: $0, large: false) }
                }
                Text("Tippen öffnet den Dienst als schwebendes Fenster. Zahlen erscheinen, sobald der Dienst einmal geöffnet war.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(28)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct WidgetCard: View {
    @EnvironmentObject private var app: AppModel
    let link: QuickLink
    let large: Bool

    var body: some View {
        let tab = app.tab(for: link)
        Button { app.open(link) } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    LinkIcon(link: link, glyph: 15)
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Text(link.shortName).font(.headline).lineLimit(1)
                    Spacer(minLength: 0)
                    if tab != nil {
                        Text("geöffnet").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if let tab { WidgetStatus(model: tab, link: link, large: large) }
                Text(link.subtitle.isEmpty ? (link.url.host ?? "") : link.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: large ? 150 : 120, alignment: .topLeading)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassCapsule(cornerRadius: 20)
    }
}

/// Zähler im Widget (nur bei geöffnetem Dienst bekannt).
private struct WidgetStatus: View {
    @ObservedObject var model: BrowserModel
    let link: QuickLink
    let large: Bool

    var body: some View {
        if let n = model.unread {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(n)).font(.system(size: large ? 38 : 28, weight: .bold)).foregroundStyle(link.color)
                Text("ungelesen").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
        } else if model.hasActivity {
            Label("Neu", systemImage: "circle.fill")
                .font(.system(size: large ? 24 : 18, weight: .bold))
                .foregroundStyle(link.color)
        }
    }
}

// MARK: Glas

extension View {
    /// Glas-Effekt ab iOS/macOS 26 (Liquid Glass), davor Material.
    @ViewBuilder func glassCapsule(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.5), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        }
    }
}

extension Color {
    static var appBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemGroupedBackground)
        #endif
    }
    static var panelBackground: Color {
        #if os(macOS)
        Color(nsColor: .textBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }
}
