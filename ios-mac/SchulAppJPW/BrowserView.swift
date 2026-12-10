import SwiftUI
import WebKit

/// Eine geöffnete Seite: Leiste mit „SchulApp“, Vor/Zurück, Titel, Neu laden, In Safari öffnen.
struct BrowserView: View {
    @ObservedObject var model: BrowserModel
    /// Zurück zur Lehrer-App (der Tab bleibt offen).
    let showApp: () -> Void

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
            Button(action: showApp) {
                Label("SchulApp", systemImage: "chevron.backward.circle")
            }
            .keyboardShortcut(.cancelAction)
            iconButton("Zurück", "chevron.backward", disabled: !model.canGoBack) { model.webView.goBack() }
                .keyboardShortcut("[", modifiers: .command)
            iconButton("Vor", "chevron.forward", disabled: !model.canGoForward) { model.webView.goForward() }
                .keyboardShortcut("]", modifiers: .command)
            Text(model.displayTitle)
                .font(.headline)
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
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        #if os(iOS)
        .padding(.vertical, 10)
        #else
        .padding(.vertical, 7)
        #endif
    }

    private func iconButton(_ title: String, _ image: String, disabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: image)
                .labelStyle(.iconOnly)
                .frame(minWidth: 28, minHeight: 28)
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

/// Tableiste: „SchulApp“ immer zuerst, dahinter die geöffneten Seiten.
struct TabStrip: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    TabChip(title: "SchulApp", systemImage: "house.fill",
                            isSelected: app.selected == nil, badge: nil, dot: false,
                            onSelect: { app.showApp() }, onClose: nil)
                    ForEach(app.tabs) { tab in
                        PageTabChip(model: tab, isSelected: app.selected === tab)
                            .id(ObjectIdentifier(tab))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .onChange(of: app.selected.map(ObjectIdentifier.init)) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id) }
            }
        }
        .background(.bar)
    }
}

private struct PageTabChip: View {
    @EnvironmentObject private var app: AppModel
    @ObservedObject var model: BrowserModel
    let isSelected: Bool

    var body: some View {
        TabChip(title: model.displayTitle, systemImage: model.isDrive ? "externaldrive" : "globe",
                isSelected: isSelected, badge: model.unread, dot: model.hasActivity,
                onSelect: { app.select(model) }, onClose: { app.close(model) })
    }
}

private struct TabChip: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    /// Ungelesene Nachrichten (roter Zähler).
    let badge: Int?
    /// Roter Punkt: neue Aktivität ohne Zahl.
    let dot: Bool
    let onSelect: () -> Void
    let onClose: (() -> Void)?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .imageScale(.small)
            Text(title)
                .lineLimit(1)
                .frame(maxWidth: 170, alignment: .leading)
            if let badge {
                Text(badge > 99 ? "99+" : String(badge))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.red, in: Capsule())
                    .accessibilityLabel("\(badge) ungelesen")
            } else if dot {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
                    .accessibilityLabel("Neue Nachrichten")
            }
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .imageScale(.small)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("Tab schließen")
            }
        }
        .font(.subheadline.weight(isSelected ? .semibold : .regular))
        .padding(.leading, 12)
        .padding(.trailing, onClose == nil ? 12 : 6)
        .padding(.vertical, 6)
        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10),
                    in: Capsule())
        .contentShape(Capsule())
        .onTapGesture(perform: onSelect)
    }
}
