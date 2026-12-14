import SwiftUI

/// Shared confirmation for personal writing, the practice visit and file export.
/// Presentation belongs to the initiating view, including when it is inside a list.
struct PracticeDecision: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    let title: String
    let detail: String
    let primary: String
    var secondary: String?
    var removesItem = false
    var stacked = false
    var commit: () -> Void = {}

    var body: some View {
        ZStack {
            Color.black.opacity(0.66).ignoresSafeArea().accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                panel.fixedSize(horizontal: false, vertical: true)
                ScrollView { panel }
            }
            .frame(maxWidth: 405)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .presentationBackground(.clear)
        .accessibilityAction(.escape) { dismiss() }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            if secondary == nil {
                HStack {
                    Spacer()
                    SymbolButton("xmark", "Close", filled: false) { dismiss() }
                        .accessibilityIdentifier("decision-close")
                        .padding(.trailing, -12)
                }
            } else {
                Color.clear.frame(height: 25)
            }
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 10)
            Text(detail)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(3)
                .padding(.bottom, 23)
            let layout = size.isAccessibilitySize || stacked
                ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                if let secondary, !stacked {
                    Button(secondary, role: .cancel) { dismiss() }
                        .buttonStyle(DecisionButton())
                }
                Button(primary, role: removesItem ? .destructive : nil) {
                    dismiss()
                    commit()
                }
                .buttonStyle(DecisionButton())
                if let secondary, stacked {
                    Button(secondary, role: .cancel) { dismiss() }
                        .buttonStyle(DecisionButton(alternate: true))
                }
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .padding(.top, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: .rect(cornerRadius: stacked ? 14 : 24))
    }
}

private struct DecisionButton: ButtonStyle {
    var alternate = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(alternate ? Color.ink : .white)
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 49)
            .background((alternate ? Color.milk : Color.action).opacity(configuration.isPressed ? 0.78 : 1), in: Capsule())
    }
}
