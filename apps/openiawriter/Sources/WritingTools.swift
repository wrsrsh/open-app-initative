import SwiftUI

struct WritingTools: View {
    @EnvironmentObject private var store: WriterStore
    @Environment(\.dismiss) private var dismiss
    let source: String
    let reveal: ((NSRange) -> Void)?
    private var options: WriterOptions { store.library.options }
    private let languages = ["en", "eo", "de", "es", "fr", "it", "pt", "nl", "da", "sv",
                             "nb", "fi", "ja", "ko", "zh-Hans", "zh-Hant", "ar", "hi"]

    var body: some View {
        let report = WriterInspection(source: source, options: options)
        Form {
            language(report)
            syntax(report)
            style(report)
            if options.style && options.checks.contains(.custom) { customRules }
            if let reveal, !report.flags.isEmpty { findings(report, reveal: reveal) }
        }
        .navigationTitle("Syntax and Style")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Apply") { dismiss() }.accessibilityIdentifier("writing.apply")
            }
        }
    }

    private func language(_ report: WriterInspection) -> some View {
        Section {
            Menu {
                Button("Automatic", systemImage: options.analysisLanguage == nil ? "checkmark" : "globe") {
                    store.edit { $0.options.analysisLanguage = nil }
                }
                ForEach(languages, id: \.self) { code in
                    let label = Locale.current.localizedString(forIdentifier: code) ?? code
                    Button(label) { store.edit { $0.options.analysisLanguage = code } }
                        .accessibilityIdentifier("writing.language." + code)
                }
            } label: {
                HStack {
                    Text("Language").foregroundStyle(.primary)
                    Spacer()
                    Text(options.analysisLanguage == nil ? "Automatic" : report.languageName)
                    Image(systemName: "chevron.up.chevron.down").font(.footnote)
                }
            }
            .accessibilityIdentifier("writing.language")
            if options.analysisLanguage == nil {
                LabeledContent("Detected", value: report.languageName)
            }
        } footer: {
            let lexical = report.lexical ? "Syntax available." : "Syntax unavailable on this device."
            let lists = WritingScan.listLanguages.contains(report.language)
                ? "Local phrase list available." : "No phrase list for this language."
            Text(lexical + " " + lists)
                .accessibilityIdentifier("writing.availability")
        }
    }

    private func syntax(_ report: WriterInspection) -> some View {
        Section {
            HStack {
                Button("All") { store.edit {
                    $0.options.parts = Set(WriterPart.allCases)
                    $0.options.syntax = true
                } }.accessibilityIdentifier("writing.all")
                Spacer()
                Text("\(options.parts.count) selected").font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("writing.parts-count")
                Spacer()
                Button("None") { store.edit {
                    $0.options.parts = []
                    $0.options.syntax = false
                } }.accessibilityIdentifier("writing.none")
            }.buttonStyle(.borderless)
            ForEach(WriterPart.allCases) { part in
                Toggle(isOn: partSetting(part)) {
                    HStack(spacing: 9) {
                        Circle().fill(Color(uiColor: part.ink)).frame(width: 10, height: 10)
                        Text(part.rawValue)
                        if report.lexical && options.syntax && options.parts.contains(part) {
                            Text("\(report.words.filter { $0.part == part }.count)")
                                .foregroundStyle(.secondary).font(.caption.monospacedDigit())
                        }
                    }
                }.accessibilityIdentifier("writing.part." + part.rawValue)
            }
        } header: {
            Text("Parts of Speech")
        } footer: {
            Text("Highlighting uses the language tools installed on this device. Turning on a category enables Syntax.")
        }
    }

    private func style(_ report: WriterInspection) -> some View {
        Section {
            ForEach(WriterWarning.allCases) { check in
                let available = WritingScan.supports(check, language: report.language)
                Toggle(isOn: ruleSetting(check)) {
                    HStack {
                        Text(check.rawValue)
                        if available && options.style && options.checks.contains(check) {
                            Text("\(report.flags.filter { $0.kind == check }.count)")
                                .foregroundStyle(.secondary).font(.caption.monospacedDigit())
                        }
                    }
                }
                .accessibilityIdentifier("writing.check." + check.rawValue)
                .disabled(!available)
            }
        } header: { Text("Style Check") }
          footer: {
              let count = report.flags.filter { $0.kind == .duplicate }.count
              VStack(alignment: .leading, spacing: 6) {
                  if options.style && options.checks.contains(.duplicate) {
                      Text(count == 1 ? "1 repeated word" : "\(count) repeated words").accessibilityIdentifier("writing.repetitions")
                  }
                  Text("Phrase lists cover English, German, French and Spanish. Possible passive voice is underlined in English. Repeated words and custom patterns work independently of the language.")
                  Text("Review each suggestion. These marks appear only in the editor.")
              }
          }
    }

    private var customRules: some View {
        Section {
            TextField("One phrase per line", text: store.setting(\.patterns), axis: .vertical)
                .lineLimit(3...8).font(.system(.body, design: .monospaced))
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .accessibilityIdentifier("writing.patterns")
        } header: { Text("Custom Patterns") }
          footer: {
              Text("Separate literal phrases with commas or new lines. Use a leading hyphen to exclude a phrase, as in -very quiet. To mark one word in context, enter night ~~train~~.")
          }
    }

    private func findings(_ report: WriterInspection, reveal: @escaping (NSRange) -> Void) -> some View {
        Section {
            ForEach(Array(report.flags.enumerated()), id: \.offset) { index, mark in
                Button { reveal(mark.range) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text((source as NSString).substring(with: mark.range))
                                .foregroundStyle(.primary).lineLimit(2)
                            Text(mark.kind.rawValue).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.left").font(.subheadline)
                    }
                }.accessibilityIdentifier("writing.finding.\(index)")
            }
        } header: { Text("Review \(report.flags.count) suggestions") }
    }

    private func partSetting(_ part: WriterPart) -> Binding<Bool> {
        Binding(get: { store.library.options.parts.contains(part) }, set: { enabled in
            store.edit { library in
                if enabled { library.options.parts.insert(part) }
                else { library.options.parts.remove(part) }
                library.options.syntax = !library.options.parts.isEmpty
            }
        })
    }

    private func ruleSetting(_ rule: WriterWarning) -> Binding<Bool> {
        Binding(get: { store.library.options.checks.contains(rule) }, set: { enabled in
            store.edit { library in
                if enabled { library.options.checks.insert(rule) }
                else { library.options.checks.remove(rule) }
                library.options.style = !library.options.checks.isEmpty
            }
        })
    }
}
