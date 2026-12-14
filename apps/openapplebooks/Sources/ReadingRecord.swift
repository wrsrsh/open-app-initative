import SwiftUI

extension Bookshelf {
    func saveReview(_ book: Book, stars: Int, draft: PrivateReview?) {
        var status = state(book)
        if stars == 0 {
            status.rating = 0
            status.review = nil
            status.pastReviews = nil
        } else {
            let old = status.review
            var updated = draft ?? old ?? PrivateReview()
            updated.rating = stars
            guard status.rating != stars || old?.title != updated.title || old?.body != updated.body ||
                  old?.nickname != updated.nickname else { return }
            if let old {
                status.pastReviews = Array(([old] + (status.pastReviews ?? [])).prefix(20))
            }
            updated.date = .now
            status.rating = stars
            status.review = updated
        }
        data.reads[book.id] = status
    }
}

struct StarRating: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var compact = false
    var body: some View {
        let rating = shelf.state(book).rating
        HStack(spacing: compact ? 2 : 6) {
            ForEach(1...5, id: \.self) { n in
                Button {
                    shelf.saveReview(book, stars: n, draft: nil)
                } label: {
                    Image(systemName: "star.fill").font(compact ? .headline : .title)
                        .opacity(n <= rating ? 1 : compact ? 0.68 : 0.15)
                        .frame(minWidth: compact ? 21 : 37, minHeight: compact ? 28 : 44)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel("\(n) of 5 stars")
                    .accessibilityAddTraits(n == rating ? .isSelected : [])
                    .accessibilityIdentifier("stars.\(book.id).\(n)")
            }
        }
    }
}

struct ReviewPage: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    @State private var order = "Most Recent"
    private var history: [PrivateReview] {
        let record = shelf.state(book)
        let items = [record.review].compactMap { $0 } + (record.pastReviews ?? [])
        switch order {
        case "Most Favorable": return items.sorted { ($0.rating ?? 0) > ($1.rating ?? 0) }
        case "Most Critical": return items.sorted { ($0.rating ?? 0) < ($1.rating ?? 0) }
        default: return items.sorted { $0.date > $1.date }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 20) {
                    VStack(spacing: 0) {
                        Text(shelf.state(book).rating == 0 ? "–" : String(shelf.state(book).rating))
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                        Text("out of 5").font(.subheadline.bold())
                    }
                    VStack(alignment: .trailing, spacing: 3) {
                        ForEach([5, 4, 3, 2, 1], id: \.self) { value in
                            HStack(spacing: 6) {
                                Text(String(repeating: "★", count: value)).font(.system(size: 9))
                                    .frame(width: 47, alignment: .trailing)
                                let count = history.filter { $0.rating == value }.count
                                ProgressView(value: Double(count), total: Double(max(1, history.count)))
                                    .tint(.gray).accessibilityLabel("\(value) stars")
                                    .accessibilityValue("\(count) saved versions")
                            }
                        }
                        Text("Rating history").font(.caption).padding(.top, 5)
                    }.foregroundStyle(.secondary)
                }.padding(.vertical, 18).accessibilityElement(children: .contain)
                VStack(spacing: 1) {
                    StarRating(book: book)
                    Text(history.isEmpty ? "Tap to rate." : "Tap to change your rating.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                HStack {
                    Text("Your Reviews").bookHeading()
                    Spacer()
                    Menu {
                        Picker("Order", selection: $order) {
                            ForEach(["Most Recent", "Most Favorable", "Most Critical"], id: \.self) { Text($0) }
                        }
                    } label: { Label("Sort", systemImage: "arrow.up.arrow.down") }
                        .accessibilityIdentifier("reviews.sort")
                }.padding(.top, 24)
                ForEach(history, id: \.date) { draft in
                    ReviewCard(review: draft, rating: draft.rating ?? 0,
                               author: draft.date == shelf.state(book).review?.date ? "Current" : "Earlier version")
                }
                Button(history.isEmpty ? "Write a Review" : "Edit Your Review", systemImage: "square.and.pencil") {
                    shelf.reviewing = book
                }.buttonStyle(.bordered).padding(.top, 16)
                Text("Only you can see your rating and the most recent versions of your review on this device.")
                    .accessibilityIdentifier("reviews.privacy")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(.horizontal, 25).padding(.bottom, 32)
        }
        .navigationTitle("Ratings & Reviews").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Write a Review", systemImage: "square.and.pencil") { shelf.reviewing = book }
                    .accessibilityIdentifier("reviews.write")
            }
        }
    }
}

struct ReviewCard: View {
    let review: PrivateReview
    let rating: Int
    let author: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !review.title.isEmpty { Text(review.title).font(.subheadline.bold()) }
            if !review.body.isEmpty { Text(review.body).font(.subheadline).textSelection(.enabled) }
            HStack {
                Text(String(repeating: "★", count: rating)).accessibilityLabel("\(rating) stars")
                if let nickname = review.nickname, !nickname.isEmpty {
                    Text(nickname).lineLimit(1)
                } else { Text(author) }
                Text(review.date, style: .date)
            }.font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 15))
    }
}

struct ReviewComposer: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State private var stars = 0
    @State private var draft = PrivateReview()
    @State private var remove = false
    @State private var loaded = false
    @State private var nickname = ""
    @State private var editingName = false
    @State private var invalidName = false
    @State private var retiredName: String?
    private enum Field: Hashable { case title, body }
    @FocusState private var typing: Field?

    private var trimmedName: String { nickname.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        ForEach(1...5, id: \.self) { n in
                            Button { typing = nil; stars = n } label: {
                                Image(systemName: "star.fill").font(.system(size: 34))
                                    .opacity(n <= stars ? 1 : 0.14).frame(minHeight: 44)
                            }.buttonStyle(.plain).accessibilityLabel("\(n) of 5 stars")
                                .accessibilityAddTraits(n == stars ? .isSelected : [])
                                .accessibilityIdentifier("review.star.\(n)")
                        }
                    }.padding(.top, 26)
                    Text(stars == 0 ? "Tap to rate." : "Tap to change your rating.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    VStack(spacing: 13) {
                        TextField("Review Title", text: $draft.title).font(.headline).focused($typing, equals: .title)
                            .accessibilityIdentifier("review.title")
                        TextField("What stayed with you?", text: $draft.body, axis: .vertical).focused($typing, equals: .body)
                            .lineLimit(6...20).accessibilityIdentifier("review.body")
                    }.padding(18).background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 16))
                        .padding(.top, 20)
                    Button {
                        typing = nil
                        nickname = draft.nickname ?? ""
                        editingName = true
                    } label: {
                        LabeledContent("Nickname", value: draft.nickname ?? "Add")
                            .font(.subheadline).padding(15)
                            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
                    }.buttonStyle(.plain).accessibilityIdentifier("review.nickname")
                    if shelf.state(book).rating != 0 {
                        Button(role: .destructive) { remove = true } label: {
                            HStack {
                                Text("Remove Rating & Review"); Spacer(); Image(systemName: "trash")
                            }.padding(15).background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
                        }
                        .accessibilityIdentifier("review.remove")
                        .confirmationDialog("Delete your rating, review and earlier versions from this device?", isPresented: $remove, titleVisibility: .visible) {
                            Button("Remove Rating & Review", role: .destructive) {
                                shelf.saveReview(book, stars: 0, draft: nil)
                                dismiss()
                            }.accessibilityIdentifier("review.delete")
                        }
                    }
                    Text("Your review is saved privately on this iPhone.").font(.footnote).foregroundStyle(.secondary)
                }.padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Enter a Nickname", isPresented: $editingName) {
                TextField("Nickname", text: $nickname)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .accessibilityIdentifier("review.nicknameInput")
                Button("Cancel", role: .cancel) {}
                if draft.nickname != nil {
                    Button("Remove", role: .destructive) { draft.nickname = nil }
                }
                Button("OK") {
                    let name = trimmedName
                    guard name.count <= 30 else { invalidName = true; return }
                    let wasRemoved = draft.nickname == nil && (shelf.state(book).pastReviews ?? []).contains {
                        $0.nickname?.localizedCaseInsensitiveCompare(name) == .orderedSame
                    }
                    if wasRemoved { retiredName = name }
                    else { draft.nickname = name }
                }.disabled(trimmedName.isEmpty)
            } message: {
                Text("This optional name appears only on your review on this device.")
            }
            .alert("Nickname Already Used", isPresented: Binding(get: { retiredName != nil }, set: { if !$0 { retiredName = nil } }), presenting: retiredName) { name in
                Button("Use Again") { draft.nickname = name }
                Button("Choose Another", role: .cancel) {}
            } message: { name in
                Text("You removed “\(name)” from an earlier version of this review. Do you want to use it again?")
            }
            .alert("Choose a shorter nickname", isPresented: $invalidName) {
                Button("Edit") { editingName = true }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Use at most 30 characters.")
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { typing = nil }.accessibilityIdentifier("review.doneTyping")
                }
                ToolbarItem(placement: .topBarLeading) { CloseButton() }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 3) {
                        Cover(book: book, width: 20, shadow: false)
                        Text("Write a Review").font(.caption.bold())
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save Review", systemImage: "checkmark") {
                        shelf.saveReview(book, stars: stars, draft: draft)
                        dismiss()
                    }.disabled(stars == 0).accessibilityIdentifier("review.save")
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                let state = shelf.state(book)
                draft = state.review ?? PrivateReview()
                stars = state.rating
            }
        }
    }
}

struct FinishedDateSheet: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State private var date = Date()
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var yearOnly = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 4) {
                HStack(spacing: 2) {
                    if yearOnly {
                        Picker("Year", selection: $year) {
                            ForEach(1800...Calendar.current.component(.year, from: .now), id: \.self) { n in Text(String(n)) }
                        }.pickerStyle(.wheel)
                    } else {
                        DatePicker("Finished on", selection: $date, in: ...Date.now, displayedComponents: .date)
                            .datePickerStyle(.wheel).labelsHidden()
                    }
                    Menu {
                        Picker("Precision", selection: $yearOnly) {
                            Text("Full Date").tag(false)
                            Text("Year Only").tag(true)
                        }
                    } label: { Image(systemName: "ellipsis").frame(width: 32, height: 32).glassEffect() }
                    .accessibilityLabel("Date precision").accessibilityIdentifier("finished.precision")
                    .accessibilityValue(yearOnly ? "Year Only" : "Full Date")
                }.frame(height: 160).clipped()
                Button {
                    var status = shelf.state(book)
                    status.finishedYearOnly = yearOnly
                    status.completed = yearOnly ? Calendar.current.date(from: DateComponents(year: year, month: 1, day: 1)) : date
                    shelf.data.reads[book.id] = status
                    dismiss()
                } label: {
                    Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 49)
                        .background(Color.primary, in: Capsule()).foregroundStyle(Color(.systemBackground))
                }.accessibilityIdentifier("finished.save")
                    .accessibilityValue(yearOnly ? String(year) : date.formatted(date: .long, time: .omitted))
                Button("Cancel") { dismiss() }.frame(minHeight: 44)
            }
            .padding(.horizontal, 22)
            .navigationTitle("Edit Finished Date").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
            .onAppear {
                date = min(shelf.state(book).completed ?? .now, .now)
                year = Calendar.current.component(.year, from: date)
                yearOnly = shelf.state(book).finishedYearOnly == true
            }
            .onChange(of: yearOnly) { _, value in
                let calendar = Calendar.current
                if value { year = calendar.component(.year, from: date) }
                else if let revised = calendar.date(byAdding: .year, value: year - calendar.component(.year, from: date), to: date) {
                    date = min(revised, .now)
                }
            }
        }
        .presentationDetents([.height(360), .large])
    }
}
