import SwiftUI

/// Fixed sample data is independent of the workspace a person is about to open.
struct WelcomeStudy: View {
    let page: Int
    private let ink = Color(red: 0.14, green: 0.15, blue: 0.24)
    private let teal = Color(red: 0.04, green: 0.5, blue: 0.39)

    var body: some View {
        ZStack {
            switch page {
            case 2: receipt
            case 3: transfer
            case 4: decisions
            default: spaces
            }
        }
        .frame(width: 348, height: 380)
        .foregroundStyle(ink)
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.medium)
        .accessibilityHidden(true)
    }

    private func stamp(_ icon: String, color: Color) -> some View {
        Image(systemName: icon).font(.system(size: 19, weight: .medium))
            .frame(width: 44, height: 44)
            .foregroundStyle(color).background(color.opacity(0.11), in: Circle())
    }

    private func plate<Content: View>(width: CGFloat = 268, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) { content() }
            .padding(21)
            .frame(width: width)
            .background(.linearGradient(colors: [.white, Color(white: 0.98)], startPoint: .topLeading,
                                        endPoint: .bottomTrailing), in: .rect(cornerRadius: 18))
            .shadow(color: ink.opacity(0.09), radius: 4, y: 2)
            .shadow(color: ink.opacity(0.1), radius: 22, y: 12)
    }

    private func item(_ title: String, hint: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 12) {
            stamp(icon, color: color)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 14, weight: .medium))
                Text(hint).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(value).font(.system(size: 14, weight: .medium)).monospacedDigit()
        }.lineLimit(1).minimumScaleFactor(0.77)
    }

    private var receipt: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20).fill(Color.iris.opacity(0.56))
                .frame(width: 215, height: 268).rotationEffect(.degrees(12)).offset(x: 22)
            plate(width: 232) {
                HStack {
                    Text("Studio supply").font(.system(size: 19, weight: .semibold))
                    Spacer()
                    BrandMark().frame(width: 24)
                }
                Text("Sample receipt").font(.callout).foregroundStyle(.secondary)
                Divider()
                ForEach([("Prints", "$54.00"), ("Mat board", "$21.40"), ("Binding", "$16.00")], id: \.0) { entry in
                    HStack {
                        Text(entry.0)
                        Spacer()
                        Text(entry.1).monospacedDigit()
                    }.font(.system(size: 14))
                }
                Divider()
                HStack {
                    Text("Total")
                    Spacer()
                    Text("$91.40").monospacedDigit()
                }.font(.system(size: 17, weight: .semibold))
                HStack(spacing: 2) {
                    ForEach(0..<43, id: \.self) { id in
                        Rectangle().frame(width: CGFloat([1, 2, 1, 4, 2, 3, 2][id % 7]), height: 22)
                    }
                }.foregroundStyle(ink.opacity(0.6)).frame(maxWidth: .infinity)
            }.rotationEffect(.degrees(-6))
            Label("Attached", systemImage: "checkmark.circle.fill")
                .font(.system(size: 15, weight: .medium)).foregroundStyle(teal)
                .padding(12).background(.white, in: Capsule())
                .shadow(color: ink.opacity(0.16), radius: 10, y: 6).offset(x: 83, y: 103)
        }
    }

    private var transfer: some View {
        ZStack {
            plate {
                item("Checking", hint: "Morrow", value: "−$200.00", icon: "building.columns", color: .iris)
                Text("From").font(.caption).foregroundStyle(.secondary)
            }.offset(x: -13, y: -67)
            plate {
                Text("To").font(.caption).foregroundStyle(.secondary)
                item("Savings", hint: "Reserve", value: "+$200.00", icon: "leaf", color: teal)
            }.offset(x: 13, y: 67)
            Image(systemName: "arrow.down")
                .font(.system(size: 22, weight: .medium)).foregroundStyle(.white)
                .frame(width: 54, height: 54).background(Color.iris.gradient, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 4))
                .shadow(color: Color.iris.opacity(0.25), radius: 12, y: 6)
        }
    }

    private var decisions: some View {
        ZStack {
            plate(width: 240) {
                item("M. Flores", hint: "Travel", value: "$85.00", icon: "airplane", color: .orange)
            }.rotationEffect(.degrees(5)).offset(x: 9, y: -97).opacity(0.55)
            plate(width: 248) {
                item("A. Shah", hint: "Workspace", value: "$60.00", icon: "pencil", color: .iris)
            }.rotationEffect(.degrees(-4)).offset(x: -15, y: 101).opacity(0.68)
            plate(width: 278) {
                HStack {
                    Text("Needs review").font(.system(size: 17, weight: .semibold))
                    Spacer()
                    Text("3").font(.callout).padding(6).background(Color.iris.opacity(0.12), in: Circle())
                }
                Divider()
                item("J. Park", hint: "Studio supplies", value: "$28.00", icon: "bag", color: teal)
                HStack(spacing: 10) {
                    Text("Decline").foregroundStyle(.secondary).frame(maxWidth: .infinity)
                    Text("Approve").foregroundStyle(.white).frame(maxWidth: .infinity)
                        .padding(10).background(Color.iris, in: Capsule())
                }.font(.system(size: 14, weight: .medium))
            }
        }
    }

    private var spaces: some View {
        VStack(spacing: 16) {
            plate(width: 262) {
                item("Morrow", hint: "Business", value: "$1,999.45", icon: "building.2", color: .iris)
                BalanceGraph(values: [4, 6, 5, 7, 6, 10, 12, 13, 11, 12, 15], selected: .constant(nil))
                    .frame(height: 50)
            }.rotationEffect(.degrees(-3)).offset(x: -9)
            plate(width: 262) {
                item("Home", hint: "Personal", value: "Savings", icon: "house", color: teal)
                HStack(spacing: 3) {
                    Capsule().fill(teal)
                    Capsule().fill(teal.opacity(0.34)).frame(width: 66)
                    Capsule().fill(ink.opacity(0.09)).frame(width: 23)
                }.frame(height: 7)
            }.rotationEffect(.degrees(3)).offset(x: 9)
        }
    }
}
