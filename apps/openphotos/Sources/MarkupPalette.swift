import SwiftUI
import UIKit

/// Give the entire toolbar button a hit area. The presented editor keeps
/// UIKit's spectrum, RGB sliders, saved swatches and alpha control.
struct MarkupPalette: UIViewControllerRepresentable {
    @Binding var choice: Color
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(choice: $choice, dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> UIColorPickerViewController {
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = true
        picker.selectedColor = UIColor(choice)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIColorPickerViewController, context: Context) {
        // The picker owns its working value while dragging, including color space.
        context.coordinator.choice = $choice
        context.coordinator.dismiss = dismiss
    }

    @MainActor final class Coordinator: NSObject, UIColorPickerViewControllerDelegate {
        var choice: Binding<Color>
        var dismiss: DismissAction

        init(choice: Binding<Color>, dismiss: DismissAction) {
            self.choice = choice
            self.dismiss = dismiss
        }

        func colorPickerViewController(_ controller: UIColorPickerViewController,
                                       didSelect color: UIColor, continuously: Bool) {
            choice.wrappedValue = Color(uiColor: color)
        }

        func colorPickerViewControllerDidFinish(_ controller: UIColorPickerViewController) {
            choice.wrappedValue = Color(uiColor: controller.selectedColor)
            dismiss()
        }
    }
}

struct MarkupSwatch: View {
    let selection: Color

    var body: some View {
        ZStack {
            Circle().strokeBorder(AngularGradient(colors: [
                .red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink, .red
            ], center: .center), lineWidth: 3)
            Circle().fill(.background).padding(3)
            Circle().fill(selection).padding(5)
                .overlay(Circle().strokeBorder(.primary.opacity(0.13), lineWidth: 0.5).padding(5))
        }
        .frame(width: 30, height: 30)
        .frame(maxWidth: .infinity, minHeight: 52)
        .contentShape(Rectangle())
    }
}
