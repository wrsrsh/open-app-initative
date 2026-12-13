import SwiftUI
import WidgetKit

extension Bookshelf {
    var readingSummary: ReadingWidgetModel? {
        guard data.shareReadingWidget == true, !guest, data.welcomed else { return nil }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let items = recent.compactMap { book -> ReadingWidgetModel.Item? in
            guard book.imported == nil, book.kind != .pdf, state(book).hidden != true, owns(book),
                  Book.catalog.contains(where: { $0.id == book.id }) else { return nil }
            let read = state(book)
            guard read.completed == nil else { return nil }
            let fraction = read.fraction.isFinite ? min(1, max(0, read.fraction)) : 0
            return .init(id: book.id, title: book.title, color: book.ink, audio: book.kind == .audio,
                         percent: Int(fraction * 100))
        }
        let dates = ReadingWidgetModel.week(at: start, calendar: calendar).filter { hasReachedGoal(on: $0) }
        return .init(date: start, items: Array(items.prefix(2)), minutes: today / 60, goal: data.minutesGoal, completed: dates)
    }

    func syncReadingWidget() {
        guard !Self.isStudying else { return }
        let current = readingSummary
        guard !widgetInitialized || current != lastWidgetSummary else { return }
        widgetInitialized = true
        lastWidgetSummary = current
        if ReadingWidgetModel.save(current) {
            WidgetCenter.shared.reloadTimelines(ofKind: ReadingWidgetModel.kind)
        }
    }

    func openWidgetLink(_ url: URL) {
        guard let route = ReadingWidgetModel.Route(url: url), data.welcomed,
              !accountVisible, reader == nil, !playerVisible, reviewing == nil,
              editingDate == nil, removing == nil, adding == nil else { return }
        tab = .home
        guard let id = route.allowedID(in: readingSummary),
              let book = recent.first(where: { $0.id == id && $0.imported == nil && owns($0) }) else { return }
        open(book)
    }
}

struct ReadingWidgetGallery: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var settings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                ForEach(ReadingWidgetSize.allCases, id: \.self) { size in
                    ReadingWidgetFace(model: .sample(), size: size, date: .now, interactive: false)
                        .frame(maxWidth: .infinity)
                        .aspectRatio(size == .medium ? 2.12 : size == .large ? 0.96 : 1, contentMode: .fit)
                        .background(ReadingWidgetGradient())
                        .clipShape(.rect(cornerRadius: 25))
                        .frame(maxWidth: size == .small ? 158 : 342, alignment: .leading)
                        .shadow(color: .black.opacity(0.10), radius: 5, y: 3)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(size.rawValue + " widget preview")
                        .accessibilityIdentifier("widget." + size.rawValue)
                }
                Text("Sample previews. To add a widget, touch and hold the Home Screen, choose Edit, then Add Widget. Search for OpenAppleBooks.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: 342, alignment: .leading)
            }.padding(.vertical, 12).padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Widget Previews").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Settings", systemImage: "gearshape") { settings = true }
                    .accessibilityIdentifier("widget.settings")
            }
        }
        .sheet(isPresented: $settings) {
            NavigationStack {
                Form {
                    Section {
                        Toggle("Show reading progress", isOn: Binding(
                            get: { shelf.data.shareReadingWidget == true },
                            set: { shelf.data.shareReadingWidget = $0 }
                        )).tint(.green).accessibilityIdentifier("widget.share")
                            .disabled(!Bookshelf.isStudying && ReadingWidgetModel.storage == nil && shelf.data.shareReadingWidget != true)
                    } footer: {
                        Text("Share up to two unfinished titles from the free catalog, reading minutes and this week’s goals with your Home Screen. Guest activity, imports, notes and hidden books stay private. Turning this off clears the shared summary. iOS controls when the widget refreshes.")
                    }
                    if Bookshelf.isStudying {
                        Text("In this example the preference is stored in the sample library only.")
                    } else if ReadingWidgetModel.storage == nil {
                        Text("This installation can preview widgets. Progress sharing needs an app group enabled in the signing profile.")
                    }
                }
                .navigationTitle("Widget Privacy").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { settings = false } } }
            }.presentationDetents([.medium, .large])
        }
    }
}
