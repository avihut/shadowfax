import SwiftUI

/// What the sheet holds: the title, the close button and every extension's rows, or the empty menu.
struct MenuView: View {
    let menu: Shadowfax
    let close: () -> Void

    var body: some View {
        NavigationStack {
            Group(sections: rows) { sections in
                // TEMPORARY: the same rows straight in a list, for a picture of what wraps how.
                if Self.temporaryRows == "straight" {
                    List { rows }
                } else if sections.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text(Words.noRows)
                        } icon: {
                            Image(systemName: "text.alignleft")
                        }
                    } description: {
                        Text(Words.noRowsDetail)
                    }
                } else {
                    list(sections)
                }
            }
            .navigationTitle(menu.title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button(role: .close, action: close)
                            .accessibilityIdentifier("menu.close")
                    }
                }
        }
    }

    private static var temporaryRows: String? {
        UserDefaults.standard.string(forKey: "ShadowfaxTemporaryRows")
    }

    private var rows: some View {
        ForEach(menu.extensions.indices, id: \.self) { index in
            rows(of: menu.extensions[index])
        }
    }

    private func rows(of one: some DebugExtension) -> AnyView {
        AnyView(one.rows)
    }

    /// The sections as the extensions wrote them. The first one without a heading is the app's loose rows, and
    /// gets the app's name.
    private func list(_ sections: SectionCollection) -> some View {
        let loose = sections.first { $0.header.isEmpty }?.id
        return List {
            ForEach(sections) { section in
                Section {
                    if Self.temporaryRows == "inner" {
                        section.content.multilineTextAlignment(.leading)
                    } else {
                        section.content
                    }
                } header: {
                    if section.id == loose {
                        Text(verbatim: Self.appName)
                    } else {
                        section.header
                    }
                } footer: {
                    section.footer
                }
            }
        }
        // A wrapped row reads from its leading edge, as in a list of the app's own. The copied environment
        // centred it.
        .multilineTextAlignment(.leading)
    }

    private static var appName: String {
        let info = Bundle.main.localizedInfoDictionary ?? [:]
        let plain = Bundle.main.infoDictionary ?? [:]
        let name = info["CFBundleDisplayName"] ?? plain["CFBundleDisplayName"] ?? plain["CFBundleName"]
        return name as? String ?? ""
    }
}
