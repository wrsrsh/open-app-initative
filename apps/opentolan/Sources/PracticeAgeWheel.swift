import SwiftUI
import UIKit

/// Keep the wheel readable even as the launch screen changes appearance.
/// Age is part of the temporary practice profile and is discarded on exit.
struct PracticeAgeWheel: UIViewRepresentable {
    @Binding var age: Int

    func makeCoordinator() -> Coordinator { Coordinator(age: $age) }

    func makeUIView(context: Context) -> UIPickerView {
        let picker = UIPickerView()
        picker.overrideUserInterfaceStyle = .dark
        picker.accessibilityIdentifier = "age"
        picker.dataSource = context.coordinator
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIView(_ picker: UIPickerView, context: Context) {
        context.coordinator.age = $age
        let row = max(0, min(87, age - 13))
        if picker.selectedRow(inComponent: 0) != row {
            picker.selectRow(row, inComponent: 0, animated: false)
        }
    }

    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var age: Binding<Int>
        init(age: Binding<Int>) { self.age = age }

        func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }

        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int { 88 }

        func pickerView(_ pickerView: UIPickerView, rowHeightForComponent component: Int) -> CGFloat {
            max(34, UIFont.preferredFont(forTextStyle: .title2).lineHeight + 6)
        }

        func pickerView(_ pickerView: UIPickerView, attributedTitleForRow row: Int,
                        forComponent component: Int) -> NSAttributedString? {
            NSAttributedString(string: String(13 + row),
                               attributes: [.foregroundColor: UIColor.white,
                                            .font: UIFont.preferredFont(forTextStyle: .title2)])
        }

        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            age.wrappedValue = row + 13
        }

        func pickerView(_ pickerView: UIPickerView, accessibilityLabelForComponent component: Int) -> String? {
            "Practice age"
        }
    }
}
