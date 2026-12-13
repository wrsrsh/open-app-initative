import SwiftUI

struct ReadingProfile: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var resetGoals = false
    @State private var name = ""
    var body: some View {
        @Bindable var shelf = shelf
        Form {
            Section("Local Reader") {
                TextField("Reader", text: $name)
                    .textContentType(.nickname)
                    .onSubmit { save() }
                HStack {
                    ForEach(AccountView.icons.indices, id: \.self) { index in
                        Button { shelf.data.avatar = index } label: {
                            Image(systemName: AccountView.icons[index])
                                .font(.largeTitle).frame(maxWidth: .infinity)
                                .foregroundStyle(index == shelf.data.avatar ? Color.blue : Color.secondary)
                        }.buttonStyle(.plain)
                            .accessibilityLabel(AccountView.names[index])
                            .accessibilityAddTraits(index == shelf.data.avatar ? .isSelected : [])
                    }
                }
            }
            Section("Browsing") {
                Toggle("Show Audiobooks Tab", isOn: $shelf.data.displayAudio)
                Toggle("Both Margins Advance", isOn: $shelf.data.preferences.bothMargins)
            }
            Section {
                Button("Clear Search History") { shelf.data.searches = []; shelf.data.viewed = [] }
                Button("Clear Reading Time", role: .destructive) { resetGoals = true }
            } footer: {
                Text("Your profile, reviews and settings belong to this device. Clearing reading time preserves book positions, notes, collections and completed titles.")
            }
        }
        .navigationTitle("Account Settings").navigationBarTitleDisplayMode(.inline)
        .onAppear { name = shelf.data.displayName ?? "" }
        .onDisappear { save() }
        .onChange(of: shelf.data.displayAudio) { _, show in
            if !show && shelf.tab == .audio { shelf.tab = .store }
        }
        .confirmationDialog("Clear all daily reading times?", isPresented: $resetGoals, titleVisibility: .visible) {
            Button("Clear Reading Time", role: .destructive) {
                shelf.data.dailyTime = [:]
                shelf.data.congratulated = nil
                shelf.data.historicalGoals = nil
            }
        }
    }
    private func save() {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        shelf.data.displayName = value.isEmpty ? nil : String(value.prefix(80))
    }
}

struct AccountBooks: View {
    @Environment(Bookshelf.self) private var shelf
    let audio: Bool
    @State private var imported = false
    private var label: String { audio ? "Audiobooks" : "Books" }
    private var books: [Book] {
        shelf.library.filter { ($0.kind == .audio) == audio && (!imported || $0.imported != nil) }
    }
    var body: some View {
        Form {
            Picker("Book origin", selection: $imported) {
                Text("All").tag(false)
                Text("Imported").tag(true)
            }.pickerStyle(.segmented).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            Section {
                group("All \(label)", items: books).accessibilityIdentifier("account.allTitles")
                group("Recently Added", items: Array(books.prefix(10)))
            }
            Section("Genres") {
                ForEach(Array(Set(books.map(\.genre))).sorted(), id: \.self) { genre in
                    group(genre, items: books.filter { $0.genre == genre })
                }
            }
        }
        .navigationTitle(label).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Close", systemImage: "xmark") { shelf.accountVisible = false } } }
    }
    private func group(_ name: String, items: [Book]) -> some View {
        NavigationLink {
            AccountTitles(title: name, books: items)
        } label: { LabeledContent(name, value: String(items.count)) }
    }
}

struct AccountTitles: View {
    @Environment(Bookshelf.self) private var shelf
    let title: String
    let books: [Book]
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if books.isEmpty { ContentUnavailableView("No Titles", systemImage: "books.vertical") }
                ForEach(books) { book in
                    Button {
                        shelf.accountVisible = false
                        Task {
                            try? await Task.sleep(for: .milliseconds(440))
                            shelf.open(book)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Cover(book: book, width: 52)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(book.title).font(.subheadline.bold())
                                Text(book.author).font(.subheadline)
                            }.multilineTextAlignment(.leading)
                            Spacer()
                            Text(book.button.uppercased()).font(.caption.bold())
                                .foregroundStyle(Color(.systemBackground)).padding(.horizontal, 14).padding(.vertical, 7)
                                .background(Color.primary, in: Capsule())
                        }.padding(.vertical, 12)
                    }.buttonStyle(.plain).accessibilityIdentifier("account.open.\(book.id)")
                    Divider().padding(.leading, 64)
                }
            }.padding(.horizontal, 18)
        }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Close", systemImage: "xmark") { shelf.accountVisible = false } } }
    }
}

struct HiddenBooks: View {
    @Environment(Bookshelf.self) private var shelf
    var body: some View {
        List(shelf.hidden) { book in
            HStack {
                Cover(book: book, width: 42)
                VStack(alignment: .leading) {
                    Text(book.title).font(.headline)
                    Text(book.author).font(.subheadline)
                }
                Spacer()
                Button("Unhide") { shelf.setHidden(book, false) }.buttonStyle(.bordered)
                    .accessibilityIdentifier("unhide.\(book.id)")
            }
        }
        .listStyle(.plain)
        .overlay {
            if shelf.hidden.isEmpty { Text("There are no hidden books.").foregroundStyle(.secondary).accessibilityIdentifier("hidden-empty") }
        }
        .navigationTitle("Manage Hidden").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Close", systemImage: "xmark") { shelf.accountVisible = false } } }
    }
}

struct DownloadedAudio: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var tracks: [Int] = []
    @State private var removing: Int?
    @State private var issue: String?
    var body: some View {
        Form {
            Section {
                ForEach(tracks, id: \.self) { n in
                    let bundled = shelf.player.isBundledChapter(n)
                    HStack {
                        Text("Track \(n)")
                        Spacer()
                        if bundled { Text("Included").foregroundStyle(.secondary) }
                        else if shelf.player.book?.id == "prideAudio" && shelf.player.track + 1 == n {
                            Text("In Player").foregroundStyle(.secondary)
                        } else {
                            Button("Remove", role: .destructive) { removing = n }
                                .accessibilityLabel("Remove download of track \(n)")
                        }
                    }
                }
            } header: { Text("Pride and Prejudice") }
            footer: { Text("Chapters 1, 2 and 5 are included. Other chapters download from the Internet Archive as you listen. Removing an extra chapter preserves your position.") }
        }
        .navigationTitle("Offline Chapters").navigationBarTitleDisplayMode(.inline)
        .onAppear { tracks = shelf.player.localChapterNumbers }
        .confirmationDialog("Remove this download?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { n in
            Button("Remove Track \(n)", role: .destructive) {
                do { try shelf.player.removeLocalChapter(n); tracks = shelf.player.localChapterNumbers }
                catch { issue = error.localizedDescription }
            }
        }
        .alert("Couldn’t Remove Track", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("OK") { issue = nil }
        } message: { Text(issue ?? "") }
    }
}
