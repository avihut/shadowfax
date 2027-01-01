import Foundation
import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// Which lines the screen shows.
enum LogFilter {
    case all, errors, own
}

extension [LogLine] {
    /// The lines of one filter that hold `query`, in their message or their category. Case and accents don't count.
    func shown(_ filter: LogFilter, query: String) -> [LogLine] {
        self.filter { line in
            let isOfKind = switch filter {
            case .all: true
            case .errors: line.isError
            case .own: line.isOwn
            }
            return isOfKind && (query.isEmpty || line.message.localizedStandardContains(query)
                || line.category.localizedStandardContains(query))
        }
    }
}

/// What the screen has of the log. It reads only while ``load()`` runs, which the screen's task does.
@MainActor
@Observable
final class LogScreenModel {
    /// Newest first. Nil until they are read.
    private(set) var lines: [LogLine]?
    /// What is said where ``lines`` is empty.
    private(set) var nothing = DiagnosticsWords.noLinesDetail
    private(set) var failure: String?
    /// The lines as text, which Share hands over. Nil with no line.
    private(set) var text: String?
    private let reader: LogReader

    init(reader: LogReader) {
        self.reader = reader
    }

    /// Reads the log. A cancelled reading changes nothing.
    func load() async {
        do {
            let read = try await reader.read()
            text = await Self.text(of: read.lines)
            failure = nil
            nothing = read.nothing
            lines = read.lines
        } catch is CancellationError {
        } catch {
            failure = error.localizedDescription
        }
    }

    @concurrent
    private nonisolated static func text(of lines: [LogLine]) async -> String? {
        LogReader.text(of: lines)
    }
}

/// The newest of the log: search and levels over the lines, newest first.
struct LogsScreen: View {
    @State private var model: LogScreenModel
    @State private var filter = LogFilter.all
    @State private var query = ""

    init(reader: LogReader) {
        _model = State(initialValue: LogScreenModel(reader: reader))
    }

    var body: some View {
        VStack(spacing: 0) {
            controls
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        #if canImport(UIKit)
        .background(Color(uiColor: .systemGroupedBackground))
        #endif
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationTitle(Text(DiagnosticsWords.logs))
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack {
                    Text(DiagnosticsWords.logs)
                        .font(.headline)
                    if let summary = model.lines.flatMap(LogReader.summary) {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("logs.since")
                    }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                if let text = model.text {
                    ShareLink(item: text) {
                        Label {
                            Text(DiagnosticsWords.shareLog)
                        } icon: {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                    .accessibilityIdentifier("logs.share")
                }
            }
        }
        // It ends with the screen: a reading under way is cancelled.
        .task { await model.load() }
    }

    /// The search field and the levels, which stay over the lines.
    private var controls: some View {
        VStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField(text: $query) {
                    Text(DiagnosticsWords.search)
                }
                .autocorrectionDisabled()
                #if os(iOS)
                    .textInputAutocapitalization(.never)
                #endif
                    .accessibilityIdentifier("logs.search")
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(DiagnosticsWords.clearSearch))
                    .accessibilityIdentifier("logs.search.clear")
                }
            }
            .padding(10)
            .background(.quaternary, in: .capsule)
            Picker(selection: $filter) {
                Text(DiagnosticsWords.allLines).tag(LogFilter.all)
                Text(DiagnosticsWords.errors).tag(LogFilter.errors)
                Text(verbatim: appName).tag(LogFilter.own)
            } label: {
                Text(DiagnosticsWords.logs)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("logs.levels")
        }
        .padding()
    }

    @ViewBuilder
    private var content: some View {
        if let lines = model.lines {
            list(of: lines)
        } else if let failure = model.failure {
            ContentUnavailableView {
                Label {
                    Text(DiagnosticsWords.unreadable)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                Text(verbatim: failure)
            }
        } else {
            ProgressView {
                Text(DiagnosticsWords.reading)
            }
        }
    }

    @ViewBuilder
    private func list(of lines: [LogLine]) -> some View {
        let shown = lines.shown(filter, query: query)
        if let since = lines.last?.since {
            if !shown.isEmpty {
                List(shown.indices, id: \.self) { LogRow(line: shown[$0]) }
            } else if query.isEmpty {
                nothing(
                    DiagnosticsWords.noneOfKind,
                    "text.alignleft",
                    DiagnosticsWords.noneOfKindDetail(lines.count, since: since),
                )
            } else {
                nothing(
                    DiagnosticsWords.nothingMatches(query),
                    "magnifyingglass",
                    DiagnosticsWords.noMatchDetail(lines.count, since: since),
                )
            }
        } else {
            nothing(DiagnosticsWords.noLines, "text.alignleft", model.nothing)
        }
    }

    private func nothing(
        _ title: LocalizedStringResource,
        _ symbol: String,
        _ detail: LocalizedStringResource,
    ) -> some View {
        ContentUnavailableView {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
            }
        } description: {
            Text(detail)
        }
    }

    private var appName: String {
        // The localized value, where the app has one.
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName")
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName")
        return name as? String ?? ""
    }
}

private struct LogRow: View {
    let line: LogLine

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(verbatim: line.time)
                    .monospacedDigit()
                Text(verbatim: line.levelName)
                    .bold()
                    .foregroundStyle(line.isError ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                Spacer()
                Text(verbatim: line.category)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(verbatim: line.message)
                .font(.footnote.monospaced())
        }
        .accessibilityElement(children: .combine)
    }
}
