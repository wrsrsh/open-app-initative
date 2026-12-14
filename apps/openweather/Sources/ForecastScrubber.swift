import SwiftUI
import UIKit

/// Keep a native adjustable control for Switch Control, VoiceOver and keyboard
/// input. Its thumb travels over the same time marks as the graph above.
struct ForecastScrubber: UIViewRepresentable {
    @Binding var position: Int
    let count: Int
    let label: String

    final class Coordinator: NSObject {
        var owner: ForecastScrubber
        init(_ owner: ForecastScrubber) { self.owner = owner }

        @MainActor @objc func changed(_ sender: UISlider) {
            let next = min(owner.count-1,max(0,Int(sender.value.rounded())))
            guard next >= 0 else { return }
            sender.value = Float(next)
            owner.position = next
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UISlider {
        let slider = UISlider(frame:.zero)
        let thumb = UIGraphicsImageRenderer(size:CGSize(width:22,height:22)).image { context in
            context.cgContext.setFillColor(UIColor(white:0.13,alpha:1).cgColor)
            context.cgContext.fillEllipse(in:CGRect(x:1,y:1,width:20,height:20))
        }
        slider.setThumbImage(thumb,for:.normal)
        slider.setThumbImage(thumb,for:.highlighted)
        slider.minimumTrackTintColor = .clear
        slider.maximumTrackTintColor = .clear
        slider.minimumValue = 0
        slider.isContinuous = true
        slider.accessibilityIdentifier = "detail-scrubber"
        slider.accessibilityLabel = "Forecast time"
        slider.addTarget(context.coordinator,action:#selector(Coordinator.changed(_:)),for:.valueChanged)
        return slider
    }

    func updateUIView(_ slider: UISlider, context: Context) {
        context.coordinator.owner = self
        slider.maximumValue = Float(max(1,count-1))
        slider.value = Float(position)
        slider.accessibilityHint = label
        slider.isEnabled = count > 1
    }
}
