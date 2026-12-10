import SwiftUI
import WebKit

/// Eine geöffnete Seite mit schlanker Leiste: Vor/Zurück, Name, Austeilen, Neu laden, Safari, Schließen.
struct BrowserView: View {
    @ObservedObject var model: BrowserModel
    /// Schließt diese Seite.
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            bar
            Divider()
            WebViewContainer(webView: model.webView)
                .overlay(alignment: .top) { progressBar }
        }
    }

    private var bar: some View {
        HStack(spacing: 14) {
            iconButton("Zurück", "chevron.backward", disabled: !model.canGoBack) { model.webView.goBack() }
                .keyboardShortcut("[", modifiers: .command)
            iconButton("Vor", "chevron.forward", disabled: !model.canGoForward) { model.webView.goForward() }
                .keyboardShortcut("]", modifiers: .command)
            Text(model.displayTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity)
            if model.isDrive {
                Button { model.runAusteilen() } label: {
                    Label("Austeilen", systemImage: "square.and.arrow.up.on.square")
                }
                .buttonStyle(.borderedProminent)
                .help("Austeiltool öffnen: Schüler-Spaces anlegen, Dateien austeilen, prüfen")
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
        .padding(.vertical, 6)
    }

    private func iconButton(_ title: String, _ image: String, disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: image)
                .labelStyle(.iconOnly)
                .frame(minWidth: 30, minHeight: 30)
                .contentShape(Rectangle())
        }
        .disabled(disabled)
        .help(title)
    }

    @ViewBuilder private var progressBar: some View {
        if model.isLoading {
            ProgressView(value: model.progress)
                .progressViewStyle(.linear)
        }
    }
}

/// Leiste mit quadratischen App-Symbolen: SchulApp zuerst, dahinter die geöffneten Dienste.
/// Tippen wechselt, gedrückt halten (Mac: Rechtsklick) bietet „Schließen“.
struct TabStrip: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    AppTile(name: "SchulApp", isSelected: app.selected == nil, badge: nil, dot: false,
                            onSelect: { app.showApp() }) {
                        Image("SchulAppLogo").resizable().scaledToFill()
                    }
                    .contextMenu {
                        Button("Alle Dienste schließen", role: .destructive) { app.closeAll() }
                        Button("Gespeicherte Anmeldedaten löschen", role: .destructive) { CredentialStore.deleteAll() }
                    }
                    ForEach(app.tabs) { tab in
                        ServiceTile(model: tab, isSelected: app.selected === tab)
                            .id(ObjectIdentifier(tab))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 6)
            }
            .onChange(of: app.selected.map(ObjectIdentifier.init)) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id) }
            }
        }
        .background(.bar)
    }
}

private struct ServiceTile: View {
    @EnvironmentObject private var app: AppModel
    @ObservedObject var model: BrowserModel
    let isSelected: Bool

    var body: some View {
        let icon = model.icon
        AppTile(name: icon.name, isSelected: isSelected, badge: model.unread, dot: model.hasActivity,
                onSelect: { app.select(model) }) {
            ZStack {
                icon.color
                Image(systemName: icon.symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .help(model.displayTitle)
        .contextMenu {
            Button("Neu laden") { model.webView.reload() }
            Button("In Safari öffnen") { model.openCurrentPageInSafari() }
            Button("Schließen", role: .destructive) { app.close(model) }
        }
    }
}

/// Ein quadratisches App-Symbol mit Namen darunter und rotem Zähler wie auf dem Home-Bildschirm.
private struct AppTile<Content: View>: View {
    let name: String
    let isSelected: Bool
    let badge: Int?
    let dot: Bool
    let onSelect: () -> Void
    @ViewBuilder let content: () -> Content

    private let size: CGFloat = 42

    var body: some View {
        VStack(spacing: 4) {
            content()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                )
                .shadow(color: .black.opacity(isSelected ? 0.25 : 0.12), radius: isSelected ? 4 : 2, y: 1)
                .overlay(alignment: .topTrailing) { badgeView.offset(x: 7, y: -6) }
                .scaleEffect(isSelected ? 1.06 : 1)
            Text(name)
                .font(.caption2.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                .lineLimit(1)
                .frame(maxWidth: 70)
            Capsule()
                .fill(isSelected ? Color.accentColor : Color.clear)
                .frame(width: 16, height: 3)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var badgeView: some View {
        if let badge {
            Text(badge > 99 ? "99+" : String(badge))
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .frame(minWidth: 18, minHeight: 18)
                .background(Color.red, in: Capsule())
                .accessibilityLabel("\(badge) ungelesen")
        } else if dot {
            Circle()
                .fill(Color.red)
                .frame(width: 11, height: 11)
                .accessibilityLabel("Neue Nachrichten")
        }
    }
}
