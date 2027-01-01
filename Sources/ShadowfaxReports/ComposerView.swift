#if canImport(UIKit)
    import QuickLook
    import SwiftUI
    import UIKit

    /// The window's clear root, which puts up the composer as a sheet as soon as it is there.
    struct ReportHost: View {
        let composer: Composer
        let environment: EnvironmentValues?
        let closed: @MainActor () -> Void
        /// Not private: the window makes this view, and a private one would take the initialiser with it.
        @State var isShown = false

        var body: some View {
            Color.clear
                .ignoresSafeArea()
                .onAppear { isShown = true }
                .sheet(isPresented: $isShown, onDismiss: closed) {
                    ReportSheet(composer: composer) { isShown = false }
                }
                // What the app set, as the menu's row saw it. Outside `.sheet`, as the core sets it for the menu.
                .transformEnvironment(\.self) { $0 = environment ?? $0 }
        }
    }

    /// The composer, and after Send what became of the report.
    private struct ReportSheet: View {
        let composer: Composer
        let close: @MainActor () -> Void
        @State private var detent: PresentationDetent = .large

        var body: some View {
            Group {
                switch composer.phase {
                case .writing:
                    ComposerScreen(composer: composer, close: close)
                case .sending:
                    SendingScreen(stop: composer.stop)
                case .sent:
                    SentScreen(done: close)
                case let .notSent(error):
                    NotSentScreen(error: error, tryAgain: composer.send, back: composer.back)
                }
            }
            .presentationDetents(composer.isWriting ? [.large] : [.medium, .large], selection: $detent)
            .onChange(of: composer.isWriting) { _, isWriting in detent = isWriting ? .large : .medium }
            .interactiveDismissDisabled(!composer.maySwipeAway)
        }
    }

    /// The report itself: where it goes, the words, the pictures as pictures and every other part in place.
    private struct ComposerScreen: View {
        @Bindable var composer: Composer
        let close: @MainActor () -> Void
        @State private var path: [Int] = []
        /// A file that the system's preview shows.
        @State private var file: URL?

        var body: some View {
            NavigationStack(path: $path) {
                List {
                    Section {
                        LabeledContent {
                            Text(ReportsWords.share)
                        } label: {
                            Text(ReportsWords.to)
                        }
                    }
                    Section {
                        TextField(text: $composer.words, prompt: Text(ReportsWords.prompt), axis: .vertical) {
                            Text(ReportsWords.prompt)
                        }
                        .lineLimit(3...)
                        .accessibilityIdentifier("composer.words")
                        if composer.hasNothing {
                            Text(ReportsWords.nothingYet)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !pictures.isEmpty {
                        Section {
                            ScrollView(.horizontal) {
                                HStack(alignment: .top, spacing: 16) {
                                    ForEach(pictures) { item in
                                        PictureTile(item: item, open: { open(item) }, remove: { remove(item) })
                                    }
                                }
                            }
                        }
                    }
                    ForEach(others) { item in
                        Section {
                            PartCard(item: item, open: { open(item) }, remove: { remove(item) })
                        }
                    }
                    Section {} footer: {
                        Text(verbatim: footer)
                    }
                }
                .navigationTitle(Text(ReportsWords.newReport))
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: Int.self) { PartScreen(composer: composer, id: $0) }
                .quickLookPreview($file)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel, action: close)
                            .accessibilityIdentifier("composer.cancel")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(role: .confirm, action: composer.send) {
                            Label {
                                Text(ReportsWords.send)
                            } icon: {
                                Image(systemName: "arrow.up")
                            }
                        }
                        .disabled(composer.hasNothing)
                        .accessibilityIdentifier("composer.send")
                    }
                }
            }
        }

        private var pictures: [ReportAssembly.Item] {
            composer.parts.filter { $0.state.made?.kind == .picture }
        }

        private var others: [ReportAssembly.Item] {
            composer.parts.filter { $0.state.made?.kind != .picture }
        }

        /// How many parts and how large, what goes outside any part, and that nothing has gone yet.
        private var footer: String {
            var lines: [LocalizedStringResource] = []
            let made = composer.parts.count { $0.state.made != nil }
            if made > 0 {
                let size = Int64(composer.size).formatted(.byteCount(style: .file))
                lines.append(ReportsWords.parts(made, size))
            }
            lines.append(ReportsWords.goesToo(ReportArchive.model, ReportArchive.systemVersion))
            lines.append(ReportsWords.staysHere)
            return lines.map { String(localized: $0) }.joined(separator: " ")
        }

        private func open(_ item: ReportAssembly.Item) {
            guard let made = item.state.made else { return }
            switch made.kind {
            // shortcut: the preview names the report's own copy, a string of letters and digits, and not the part.
            // The real thing hands the preview a copy under the part's title.
            case .file, .recording: file = made.url
            case .picture, .text, .values: path.append(item.id)
            }
        }

        private func remove(_ item: ReportAssembly.Item) {
            composer.remove(item.id)
        }
    }

    private struct RemoveButton: View {
        let item: ReportAssembly.Item
        let remove: @MainActor () -> Void

        var body: some View {
            Button(action: remove) {
                Image(systemName: "xmark.circle.fill")
                    .imageScale(.large)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.primary, .regularMaterial)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(ReportsWords.remove(item.title)))
            .accessibilityIdentifier("composer.part.\(item.id).remove")
        }
    }

    private struct PictureTile: View {
        let item: ReportAssembly.Item
        let open: @MainActor () -> Void
        let remove: @MainActor () -> Void

        var body: some View {
            VStack(alignment: .leading) {
                Button(action: open) {
                    Group {
                        if let url = item.state.made?.url {
                            LoadedPicture(url: url)
                        }
                    }
                    .frame(width: 108, height: 234)
                    .clipShape(.rect(cornerRadius: 9))
                    .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.separator) }
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(ReportsWords.open(item.title)))
                .accessibilityIdentifier("composer.part.\(item.id).open")
                .overlay(alignment: .topTrailing) { RemoveButton(item: item, remove: remove) }
                Text(verbatim: item.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 108, alignment: .leading)
            }
        }
    }

    private struct LoadedPicture: View {
        let url: URL
        @State private var image: UIImage?

        var body: some View {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: "photo")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .task {
                image = await UIImage(contentsOfFile: url.path(percentEncoded: false))?.byPreparingForDisplay()
            }
        }
    }

    /// A part that isn't a picture: its name and size, what is in it, and the button that removes it.
    private struct PartCard: View {
        let item: ReportAssembly.Item
        let open: @MainActor () -> Void
        let remove: @MainActor () -> Void
        /// The first lines of a part that is text or values.
        @State private var text = ""

        var body: some View {
            VStack(alignment: .leading) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(verbatim: item.title)
                            .font(.subheadline.bold())
                        if let made = item.state.made {
                            Text(Int64(made.size), format: .byteCount(style: .file))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    RemoveButton(item: item, remove: remove)
                }
                switch item.state {
                case let .made(made):
                    Button(action: open) {
                        Group {
                            if text.isEmpty {
                                Text(ReportsWords.open)
                            } else {
                                Text(verbatim: text)
                                    .font(.footnote)
                                    .foregroundStyle(.primary)
                                    .lineLimit(4)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("composer.part.\(item.id).open")
                    .task { text = await (try? PartText.read(made, limit: 2000)) ?? "" }
                case .failed:
                    Text(ReportsWords.failed)
                        .foregroundStyle(.red)
                case .offered, .making:
                    ProgressView()
                }
            }
        }
    }

    /// One part, whole.
    private struct PartScreen: View {
        let composer: Composer
        let id: Int

        var body: some View {
            if let item = composer.parts.first(where: { $0.id == id }), let made = item.state.made {
                Group {
                    if made.kind == .picture {
                        LoadedPicture(url: made.url)
                            .accessibilityElement()
                            .accessibilityLabel(Text(verbatim: item.title))
                            .accessibilityIdentifier("part.picture")
                    } else {
                        WholeText(made: made)
                    }
                }
                .navigationTitle(Text(verbatim: item.title))
                .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    private struct WholeText: View {
        let made: ReportAssembly.Made
        @State private var lines: [Substring] = []

        var body: some View {
            ScrollView {
                // Line by line, and only those on the screen: a log can be very long.
                LazyVStack(alignment: .leading) {
                    ForEach(lines.indices, id: \.self) { index in
                        Text(verbatim: lines[index].isEmpty ? " " : String(lines[index]))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .font(made.kind == .text ? .footnote.monospaced() : .body)
            .textSelection(.enabled)
            .task {
                let text = await (try? PartText.read(made)) ?? ""
                lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            }
        }
    }

    private struct SendingScreen: View {
        let stop: @MainActor () -> Void

        var body: some View {
            VStack(spacing: 20) {
                Text(ReportsWords.sending)
                    .font(.headline)
                ProgressView()
                HStack {
                    Text(ReportsWords.to)
                    Text(ReportsWords.share)
                }
                Button(action: stop) {
                    Label {
                        Text(ReportsWords.stop)
                    } icon: {
                        Image(systemName: "stop.fill")
                    }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("sending.stop")
            }
            .padding()
        }
    }

    private struct SentScreen: View {
        let done: @MainActor () -> Void

        var body: some View {
            ContentUnavailableView {
                Label {
                    Text(ReportsWords.sent)
                } icon: {
                    Image(systemName: "checkmark")
                }
            } description: {
                Text(ReportsWords.sentDetail)
            } actions: {
                Button(action: done) { Text(ReportsWords.done) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("sent.done")
            }
        }
    }

    private struct NotSentScreen: View {
        let error: any Error
        let tryAgain: @MainActor () -> Void
        let back: @MainActor () -> Void

        var body: some View {
            ContentUnavailableView {
                Label {
                    Text(ReportsWords.notSent)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                Text(verbatim: error.localizedDescription)
                Text(ReportsWords.notSentDetail)
            } actions: {
                Button(action: tryAgain) { Text(ReportsWords.tryAgain) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("notSent.tryAgain")
                Button(action: back) { Text(ReportsWords.back) }
                    .accessibilityIdentifier("notSent.back")
            }
        }
    }
#endif
