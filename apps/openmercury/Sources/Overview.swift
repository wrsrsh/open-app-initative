import SwiftUI

struct BalanceGraph: View {
    let values: [Int]
    @Binding var selected: Int?
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let bottom = values.min() ?? 0
            let range = max(1, (values.max() ?? 0) - bottom)
            let count = max(1, values.count - 1)
            let points = values.enumerated().map { i, v in
                CGPoint(x: width * CGFloat(i) / CGFloat(count),
                        y: height * (0.04 + 0.52 * (1 - CGFloat(v - bottom) / CGFloat(range))))
            }
            let stroke = Path { line in
                if let first = points.first { line.move(to: first) }
                for i in points.indices.dropFirst() {
                    let x = (points[i].x + points[i-1].x) / 2
                    line.addCurve(to: points[i], control1: CGPoint(x: x, y: points[i-1].y), control2: CGPoint(x: x, y: points[i].y))
                }
            }
            ZStack(alignment: .topLeading) {
                Path { fill in
                    fill.addPath(stroke)
                    fill.addLine(to: CGPoint(x: width, y: height))
                    fill.addLine(to: CGPoint(x: 0, y: height))
                    fill.closeSubpath()
                }
                .fill(.linearGradient(colors: [Color.iris.opacity(0.24), Color.iris.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                stroke.stroke(Color.iris.opacity(0.67), lineWidth: 1)
                if let selected, points.indices.contains(selected) {
                    let point = points[selected]
                    Rectangle().fill(Color.iris.opacity(0.3)).frame(width: 1, height: height).offset(x: point.x)
                    Circle().fill(Color.iris).frame(width: 10, height: 10)
                        .overlay(Circle().stroke(.background, lineWidth: 1.5)).position(point)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { touch in
                let position = min(1, max(0, touch.location.x / max(1, width)))
                selected = Int((position * CGFloat(count)).rounded())
            })
            .accessibilityElement().accessibilityLabel("Balance chart")
            .accessibilityValue(Cash.string(values.indices.contains(selected ?? count) ? values[selected ?? count] : 0))
            .accessibilityAdjustableAction { direction in
                selected = min(count, max(0, (selected ?? count) + (direction == .increment ? 1 : -1)))
            }
            .accessibilityIdentifier("balance.chart")
        }
    }
}

func dateLabel(_ day: Int) -> String {
    switch day {
    case 0: return "Today"
    case -1: return "Yesterday"
    default: return Calendar.current.date(byAdding: .day, value: day, to: .now)?.formatted(.dateTime.month().day()) ?? ""
    }
}

struct HeaderLink: View {
    let label: String
    let route: BankLink
    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 7) {
                Text(label).font(.title3.weight(.medium))
                Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
            }.foregroundStyle(.primary)
        }.buttonStyle(.plain)
    }
}

struct Overview: View {
    let space: Workspace
    let hidden: Bool
    let showCards: () -> Void
    let showCard: (String) -> Void
    @State private var days = 30
    @State private var cursor: Int?
    private var chart: BalanceTimeline { BalanceTimeline(space: space, days: days) }
    private var day: Int { chart.day(at: cursor) }
    private var value: Int { space.balance(through: day) }
    private var period: String {
        if cursor != nil { return dateLabel(day) }
        return days == 365 ? "Past year" : "Last \(days) days"
    }
    private var window: LedgerWindow { chart.statement(at: cursor) }
    private var summary: (credit: Int, debit: Int) {
        let report = ActivityStatement(space: space, window: window)
        return (report.received, report.spent)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                VStack(alignment: .leading, spacing: 9) {
                    NavigationLink(value: BankLink.accounts) {
                        HStack(spacing: 7) {
                            Text(cursor == nil ? "Mercury balance" : dateLabel(day))
                                .font(.headline.weight(.medium))
                            Image(systemName: "info.circle").font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("accounts.details")
                    let parts = Cash.string(value).components(separatedBy: ".")
                    HStack(alignment: .top, spacing: 1) {
                        Text(hidden ? "••••••" : parts[0]).font(.system(size: 30, weight: .medium)).tracking(-0.7)
                        if !hidden { Text("." + parts[1]).font(.headline).padding(.top, 2) }
                    }
                    .monospacedDigit().accessibilityElement(children: .combine)
                    .accessibilityLabel(hidden ? "Hidden" : Cash.string(value)).accessibilityIdentifier("balance.amount")
                    HStack(spacing: 11) {
                        Menu {
                            ForEach([7,30,90,365], id: \.self) { d in
                                Button(d == 365 ? "One year" : "\(d) days") { days = d; cursor = nil }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text(days == 365 ? "1Y" : "\(days)D")
                                Image(systemName: "chevron.down").font(.caption2)
                            }
                        }.tint(.primary).accessibilityIdentifier("chart.period")
                        money(summary.credit, income: true, icon: true)
                        money(summary.debit, income: false, icon: true)
                        if cursor != nil {
                            Button("Reset") { cursor = nil }.font(.caption).accessibilityIdentifier("chart.reset")
                        }
                    }.font(.footnote).lineLimit(1).minimumScaleFactor(0.75)
                }.padding(.horizontal, 21).padding(.top, 16)
                BalanceGraph(values: hidden ? [0, 0] : chart.amounts, selected: $cursor)
                    .frame(height: 178).allowsHitTesting(!hidden).accessibilityHidden(hidden)
                    .overlay(alignment: .bottom) { Divider() }
                VStack(alignment: .leading, spacing: 17) {
                    HeaderLink(label: period, route: .statement(window))
                        .disabled(hidden)
                        .accessibilityIdentifier("statement.open")
                    NavigationLink(value: BankLink.statement(window)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Money in")
                                money(summary.credit, income: true, icon: true)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Money spent")
                                money(summary.debit, income: false, icon: true)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.font(.subheadline)
                    }.buttonStyle(.plain).disabled(hidden)
                    Divider().padding(.vertical, 6)
                    Button(action: showCards) {
                        HStack(spacing: 7) {
                            Text("Cards").font(.title3.weight(.medium))
                            Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("home.cards")
                    ForEach(space.cards) { item in
                        Button { showCard(item.id) } label: { CardRow(card: item) }
                            .buttonStyle(.plain).accessibilityIdentifier("home.card." + item.id)
                    }
                    Divider().padding(.vertical, 5)
                    if space.personal {
                        HeaderLink(label: "Savings allocation", route: .allocation).disabled(hidden)
                        if hidden {
                            Text("Amounts hidden").font(.subheadline).foregroundStyle(.secondary)
                        } else { AllocationBar(space: space) }
                    } else if space.waiting > 0 {
                        Text("Needs review  ·  \(space.waiting)").font(.headline)
                        ForEach(space.requests.filter { $0.state == .waiting }) { item in
                            NavigationLink(value: BankLink.request(item.id)) {
                                HStack {
                                    Label(item.name, systemImage: "doc.text")
                                    Spacer()
                                    Text(hidden ? "••••" : Cash.string(item.cents))
                                }
                            }.buttonStyle(.plain)
                        }
                        Divider()
                    }
                    Text("Transactions").font(.title3.weight(.medium))
                    ForEach(space.activity.filter { cursor == nil || $0.day == day }.prefix(5)) { record in
                        NavigationLink(value: BankLink.activity(record.id)) {
                            ActivityRow(record: record, hidden: hidden)
                        }.buttonStyle(.plain)
                    }
                    if cursor != nil, !space.activity.contains(where: { $0.day == day }) {
                        Text("No activity \(dateLabel(day).lowercased())").foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 21).padding(.bottom, 24)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: cursor)
        .onChange(of: hidden) { cursor = nil }
    }

    private func money(_ amount: Int, income: Bool, icon: Bool) -> some View {
        HStack(spacing: 5) {
            if icon { Image(systemName: income ? "arrow.up.right" : "arrow.down.right").foregroundStyle(income ? Color.gain : Color.spend) }
            Text(hidden ? "••••" : Cash.string(income ? amount : -amount))
        }.monospacedDigit()
    }
}

struct ActivityRow: View {
    let record: Activity
    var hidden = false
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: record.symbol).foregroundStyle(.secondary)
                .frame(width: 38, height: 38).background(Color.panel, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(record.name).font(.body.weight(.medium)).lineLimit(1)
                Text(record.pending ? "Pending" : record.category)
                    .font(.caption).foregroundStyle(record.pending ? Color.orange : .secondary)
            }
            Spacer()
            if record.hasReceipt { Image(systemName: "paperclip").font(.caption) }
            Text(hidden ? "••••" : Cash.string(record.cents, signed: true))
                .font(.subheadline).monospacedDigit().foregroundStyle(!hidden && record.cents > 0 ? Color.gain : .primary)
        }.padding(.vertical, 4).contentShape(Rectangle())
    }
}
