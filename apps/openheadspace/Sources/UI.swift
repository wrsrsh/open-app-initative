import SwiftUI

struct PrimaryButton: View {
    let title: String
    let symbol: String?
    let action: () -> Void
    var color = Color.action
    @Environment(\.isEnabled) private var enabled

    init(_ title: String, symbol: String? = nil, color: Color = .action, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.color = color
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if let symbol { Image(systemName: symbol).font(.system(size: 14, weight: .bold)) }
                Text(title).font(.display(17))
            }
            .foregroundStyle(.white)
            .padding(.vertical, 13).padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color.opacity(enabled ? 1 : 0.4), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct OutlineButton: View {
    let title: String
    let action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View {
        Button(action: action) {
            Text(title).font(.display(16))
                .padding(12).frame(maxWidth: .infinity, minHeight: 48)
                .overlay(Capsule().stroke(.primary.opacity(0.21), lineWidth: 1.5))
                .contentShape(Capsule())
        }.buttonStyle(.plain)
    }
}

struct SymbolButton: View {
    let symbol: String
    let label: String
    var dark: Bool
    var filled: Bool
    let action: () -> Void

    init(_ symbol: String, _ label: String, dark: Bool = false, filled: Bool = true, action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.dark = dark
        self.filled = filled
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(dark ? .white : Color.ink)
                .frame(width: 41, height: 41)
                .background((dark ? Color.midnight : .white).opacity(filled ? 0.94 : 0), in: Circle())
                .frame(width: 45, height: 45).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .buttonStyle(.plain)
    }
}

struct BackButton: View {
    @EnvironmentObject private var store: PracticeStore
    var dark = false
    var filled = true
    var body: some View {
        SymbolButton("chevron.left", "Back", dark: dark, filled: filled) { store.back() }
            .accessibilityIdentifier("back")
    }
}

struct TopBar: View {
    var title = ""
    var dark = false
    var body: some View {
        HStack {
            BackButton(dark: dark, filled: false)
            Spacer()
        }
        .overlay { Text(title).font(.display(18)).lineLimit(1).padding(.horizontal, 52) }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .foregroundStyle(dark ? .white : Color.ink)
        .background(dark ? Color.midnight : .white)
    }
}

struct Page<Content: View>: View {
    let title: String
    let dark: Bool
    let content: Content
    init(_ title: String, dark: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.dark = dark
        self.content = content()
    }
    var body: some View {
        VStack(spacing: 0) {
            TopBar(dark: dark)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(title).font(.display(32)).tracking(-0.8).accessibilityAddTraits(.isHeader)
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24).padding(.bottom, 34)
            }.scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(dark ? .white : Color.ink)
        .background((dark ? Color.midnight : .white).ignoresSafeArea())
    }
}

struct SectionHeading: View {
    let text: String
    var link: String?
    var action: (() -> Void)?
    init(_ text: String, link: String? = nil, action: (() -> Void)? = nil) {
        self.text = text
        self.link = link
        self.action = action
    }
    var body: some View {
        HStack(alignment: .center) {
            Text(text).font(.display(21)).tracking(-0.45).accessibilityAddTraits(.isHeader)
            if let link, let action {
                Spacer(minLength: 8)
                Button(link, action: action).font(.display(14, weight: .medium))
                    .buttonStyle(.plain)
                    .underline().frame(minHeight: 36)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ChoiceMark: View {
    let selected: Bool
    var body: some View {
        Circle()
            .strokeBorder(selected ? Color.action : Color.gray.opacity(0.4), lineWidth: selected ? 8 : 2)
            .frame(width: 24, height: 24).accessibilityHidden(true)
    }
}

struct ChoiceRow: View {
    let title: String
    let selected: Bool
    var dark = false
    var art: SceneArt? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let art { Artwork(art).frame(width: 42, height: 42).clipShape(Circle()) }
                Text(title).font(.display(17, weight: .medium))
                Spacer()
                ChoiceMark(selected: selected)
            }
            .padding(.leading, art == nil ? 20 : 9)
            .padding(.trailing, 18).padding(.vertical, art == nil ? 15 : 8)
            .frame(minHeight: 56)
            .background(dark ? Color.indigoCard : .milk, in: Capsule())
            .contentShape(Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct LinkRow: View {
    let symbol: String
    let title: String
    let value: String?
    let action: () -> Void
    init(_ symbol: String, _ title: String, value: String? = nil, action: @escaping () -> Void) {
        self.symbol = symbol; self.title = title; self.value = value; self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 19, weight: .medium))
                    .frame(width: 26).accessibilityHidden(true)
                Text(title).font(.display(17, weight: .medium)).multilineTextAlignment(.leading)
                Spacer()
                if let value { Text(value).font(.display(15, weight: .regular)).foregroundStyle(.secondary) }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary).accessibilityHidden(true)
            }.frame(maxWidth: .infinity, minHeight: 58).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct ShelfRow: View {
    let item: Practice
    var dark = false
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        HStack(spacing: 8) {
            Button { store.open(.detail(item)) } label: {
                HStack(spacing: 14) {
                    Artwork(item.art).frame(width: 76, height: 70).clipShape(.rect(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.title).font(.display(16)).lineLimit(3).multilineTextAlignment(.leading)
                        Text(item.detail).font(.display(13, weight: .regular)).foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("row-" + item.id)
            ItemMenu(item: item)
        }.foregroundStyle(dark ? .white : .ink)
    }
}

struct ItemMenu: View {
    let item: Practice
    @EnvironmentObject private var store: PracticeStore
    private var saved: Bool { store.journal.favorites.contains(item.id) }
    private var pinned: Bool { store.journal.pinned.contains(item.id) }
    var body: some View {
        Menu {
            Button { store.begin(item) } label: { Label("Play", systemImage: "play.fill") }
            Button { store.journal.toggleFavorite(item.id) } label: {
                Label(saved ? "Remove from Favorites" : "Add to Favorites", systemImage: saved ? "heart.slash" : "heart")
            }
            Button { store.journal.togglePin(item.id) } label: {
                Label(pinned ? "Remove from Downloads" : "Save to Downloads", systemImage: pinned ? "minus.circle" : "arrow.down.to.line")
            }
            ShareLink(item: "\(item.title) • \(item.detail)\n\(item.about)\nOpenHeadspace")
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 17, weight: .heavy))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("More options for \(item.title)")
            .accessibilityIdentifier("options-" + item.id)
    }
}

struct ActivityCard: View {
    @EnvironmentObject private var store: PracticeStore
    let item: Practice
    var width: CGFloat = 166
    var dark = false
    var body: some View {
        Button { store.open(.detail(item)) } label: {
            VStack(alignment: .leading, spacing: 0) {
                Artwork(item.art).frame(width: width, height: width * 0.72)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay(alignment: .topTrailing) {
                        if store.journal.completedToday(item.id) {
                            Image(systemName: "checkmark.circle.fill").font(.title3)
                                .foregroundStyle(Color.ink, .white).padding(8)
                                .accessibilityLabel("Completed today")
                        }
                    }
                Text(item.title).font(.display(16)).padding(.top, 10)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text(item.detail).font(.display(13, weight: .regular)).foregroundStyle(.secondary)
                    .padding(.top, 3)
            }
            .frame(width: width, alignment: .leading)
            .foregroundStyle(dark ? .white : Color.ink)
            .multilineTextAlignment(.leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("card-" + item.id)
    }
}

struct Carousel: View {
    let items: [Practice]
    var width: CGFloat = 166
    var dark = false
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(items) { item in ActivityCard(item: item, width: width, dark: dark) }
            }.scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, 24, for: .scrollContent)
        .padding(.horizontal, -24)
    }
}

struct EmptyShelf: View {
    let art: SceneArt
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 12) {
            Artwork(art).frame(width: 142, height: 142).clipShape(Circle()).padding(.bottom, 10)
            Text(title).font(.display(22))
            Text(message).font(.display(16, weight: .regular)).lineSpacing(4).foregroundStyle(.secondary)
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 38)
    }
}

struct Wordmark: View {
    var body: some View {
        HStack(spacing: 9) {
            Circle().fill(Color.zest).frame(width: 35, height: 35).accessibilityHidden(true)
            Text("openheadspace").font(.display(25)).tracking(-1.4)
        }.foregroundStyle(Color.ink).accessibilityElement(children: .combine).accessibilityLabel("OpenHeadspace")
    }
}

struct Avatar: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        Artwork(SceneArt(rawValue: store.journal.avatar) ?? .sunrise).clipShape(Circle())
    }
}
