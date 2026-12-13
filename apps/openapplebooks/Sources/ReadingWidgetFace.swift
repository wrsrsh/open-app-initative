import SwiftUI

enum ReadingWidgetSize: String, CaseIterable {
    case large, medium, small
}

struct ReadingWidgetGradient: View {
    var body: some View {
        LinearGradient(colors: [Color(rgb: 0xF6B545), Color(rgb: 0xEA6F2A)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// The app gallery and WidgetKit share typography, covers and goal presentation.
struct ReadingWidgetFace: View {
    let model: ReadingWidgetModel?
    let size: ReadingWidgetSize
    let date: Date
    var interactive = true

    private var small: Bool { size == .small }
    private var large: Bool { size == .large }
    private var items: [ReadingWidgetModel.Item] { Array((model?.items ?? []).prefix(small ? 1 : 2)) }

    var body: some View {
        GeometryReader { box in
            let side = min(box.size.width, box.size.height)
            let pad = min(18, max(12, side * 0.09))
            let height = min(large ? 162 : small ? 94 : 74, side * (large ? 0.45 : small ? 0.58 : 0.45))
            VStack(alignment: .leading, spacing: large ? 14 : 6) {
                if !small {
                    HStack {
                        Text(items.isEmpty ? "Reading" : "Continue")
                            .font(.system(size: large ? 19 : 15, weight: .bold, design: .serif))
                        Spacer()
                        icon
                    }
                }
                if items.isEmpty {
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 6) {
                        if small { icon }
                        Text(model == nil ? "Open your library" : "Pick a book")
                            .font(.system(size: large ? 27 : 20, weight: .bold, design: .serif))
                            .minimumScaleFactor(0.7).lineLimit(2)
                        if !small {
                            Text(model == nil ? "Reading progress is private." : "Find a free classic in the Book Store.")
                                .font(.subheadline).lineLimit(2).minimumScaleFactor(0.8)
                        }
                    }
                    Spacer(minLength: 0)
                } else {
                    HStack(alignment: .center, spacing: 7) {
                        ForEach(items) { book in
                            if interactive && !small {
                                Link(destination: ReadingWidgetModel.Route.resume(book.id).url) {
                                    entry(book, height: height)
                                }
                            } else { entry(book, height: height) }
                        }
                        if small { Spacer(minLength: 0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .topTrailing) { if small { icon } }
                }
                Spacer(minLength: 0)
                if let model {
                    goal(model)
                } else if large {
                    Text("Turn on progress in Reading Widgets to show your current books and daily goal.")
                        .font(.body).lineLimit(4).minimumScaleFactor(0.7)
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Color.white)
            .frame(width: max(1, box.size.width - 2 * pad), height: max(1, box.size.height - 2 * pad), alignment: .topLeading)
            .padding(pad)
        }
    }

    private var icon: some View {
        Image(systemName: "book.fill").font(.system(size: large ? 19 : 15, weight: .bold)).accessibilityHidden(true)
    }

    private func entry(_ item: ReadingWidgetModel.Item, height: CGFloat) -> some View {
        let width = item.audio ? height * (large ? 0.82 : 1.0) : height / 1.48
        return HStack(spacing: 7) {
            ZStack {
                if item.id == "pride" || item.id == "prideAudio" {
                    AustenJacket(width: width, audio: item.audio)
                } else {
                    ZStack(alignment: .topLeading) {
                        Rectangle().fill(Color(rgb: item.color).gradient)
                        Circle().stroke(.white.opacity(0.35), lineWidth: 1)
                            .offset(x: width * 0.4, y: width * 0.44)
                        Text(item.title).font(.system(size: width * 0.17, weight: .bold, design: .serif))
                            .multilineTextAlignment(.leading).lineLimit(5).minimumScaleFactor(0.61)
                            .padding(width * 0.09)
                    }
                }
                LinearGradient(colors: [.black.opacity(0.26), .white.opacity(0.17), .clear],
                               startPoint: .leading, endPoint: .init(x: 0.08, y: 0.5))
            }
            .frame(width: width, height: item.audio ? width : height)
            .clipShape(.rect(cornerRadius: item.audio ? 4 : 2))
            .shadow(color: .black.opacity(0.26), radius: 5, y: 4)
            .accessibilityHidden(true)
            if !small {
                VStack(alignment: .leading, spacing: 1) {
                    if !large {
                        Text(item.title).font(.system(size: 12, weight: .semibold)).lineLimit(3).minimumScaleFactor(0.75)
                    }
                    Text("\(item.percent)%").font(.system(size: large ? 14 : 12, weight: .medium))
                }
            }
        }
        .frame(maxWidth: small ? nil : .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(item.audio ? "audiobook" : "book"), \(item.percent) percent")
    }

    @ViewBuilder
    private func goal(_ summary: ReadingWidgetModel) -> some View {
        let achieved = summary.reached(on: date)
        let minutes = summary.currentMinutes(at: date)
        if large {
            VStack(alignment: .leading, spacing: 11) {
                Text("Today’s Reading").font(.system(size: 17, weight: .bold, design: .serif))
                HStack(spacing: 6) {
                    ForEach(ReadingWidgetModel.week(at: date), id: \.self) { day in
                        let today = Calendar.current.isDate(day, inSameDayAs: date)
                        let read = summary.reached(on: day)
                        let fill: Color = today ? .white.opacity(0.65) : read ? .black.opacity(0.16) : .clear
                        Text(day, format: .dateTime.weekday(.narrow)).font(.system(size: 14, weight: .bold))
                            .foregroundStyle(today ? Color(rgb: 0x8F3A0F) : .white)
                            .frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                            .background(fill, in: Circle())
                            .overlay { if !read && !today { Circle().stroke(.black.opacity(0.15), lineWidth: 3) } }
                            .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                            .accessibilityValue(read ? "Goal reached" : "Goal pending")
                    }
                }.frame(maxHeight: 37)
                Text(achieved ? "You’ve reached your daily goal!" : "\(minutes) of your \(summary.goal)-minute goal")
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1).minimumScaleFactor(0.73).frame(maxWidth: .infinity)
            }
        } else {
            HStack(spacing: 4) {
                Image(systemName: achieved ? "checkmark.circle.fill" : "clock")
                Text(achieved ? "Goal achieved" : "\(minutes) of \(summary.goal) min")
            }.font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}
