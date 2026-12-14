import MapKit
import UIKit

/// For ordinary airports, let MapKit manage the annotation and its tap.
/// The focused airport uses the very same caption as a standalone control.
final class AirportMapCallout: MKAnnotationView {
    private let button = AirportCaptionButton(frame: .zero)

    func configure(airport: Airport, weather: String?, saved: Bool) {
        button.configure(airport: airport, weather: weather, saved: saved)
        button.isUserInteractionEnabled = false
        button.isAccessibilityElement = false
        if button.superview == nil { addSubview(button) }
        clipsToBounds = false
        displayPriority = saved && weather == nil ? .defaultHigh : .required
        isAccessibilityElement = true
        accessibilityIdentifier = button.accessibilityIdentifier
        accessibilityTraits = .button
        accessibilityLabel = button.accessibilityLabel
        accessibilityValue = button.accessibilityValue
        accessibilityHint = button.accessibilityHint
        button.accessibilityIdentifier = nil
        apply(nil, anchor: .zero)
    }

    func request(at point: CGPoint) -> FlightMapCaption { button.request(at: point) }

    func apply(_ label: CGRect?, anchor: CGPoint) {
        let size = label?.size ?? CGSize(width: 44, height: 44)
        let offset = CGPoint(x: (label?.midX ?? anchor.x) - anchor.x,
                             y: (label?.midY ?? anchor.y) - anchor.y)
        if bounds.size != size { bounds.size = size }
        if centerOffset != offset { centerOffset = offset }
        button.frame = bounds
        button.apply(label, anchor: anchor)
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        button.point(inside: button.convert(point, from: self), with: event)
    }
}

/// MapKit anchors the annotation at the airport, even when the camera
/// places its text above, beside or below it. Only the label is displaced.
final class AirportCaptionButton: UIControl {
    private let caption = UILabel()
    private let pinDot = UIView()
    private let stem = UIView()
    private var kind = FlightMapCaption.Kind.city
    private var labelWidth: CGFloat = 44
    private var code = ""
    private var fullText = ""

    func configure(airport: Airport, weather: String?, saved: Bool) {
        code = airport.code
        let title: String
        if let weather {
            kind = .observation
            title = weather
        } else if saved {
            kind = .favorite
            title = "★ " + airport.code
        } else {
            kind = .city
            title = airport.city + "  " + airport.code
        }
        fullText = title
        caption.text = title
        caption.font = .systemFont(ofSize: 12, weight: kind == .city ? .semibold : .bold)
        caption.textColor = kind == .observation ? .label : .white
        caption.backgroundColor = kind == .observation ? .secondarySystemGroupedBackground : .systemBlue
        caption.textAlignment = .center
        caption.minimumScaleFactor = 0.75
        caption.adjustsFontSizeToFitWidth = true
        caption.clipsToBounds = true
        caption.sizeToFit()
        labelWidth = max(58, min(144, ceil(caption.bounds.width + 16)))
        caption.isUserInteractionEnabled = false
        pinDot.backgroundColor = .systemBlue
        pinDot.layer.cornerRadius = 6
        pinDot.layer.borderWidth = 2
        pinDot.layer.borderColor = UIColor.white.cgColor
        pinDot.isUserInteractionEnabled = false
        stem.backgroundColor = .white.withAlphaComponent(0.74)
        stem.isUserInteractionEnabled = false
        addSubview(stem)
        addSubview(pinDot)
        addSubview(caption)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 3
        layer.shadowOffset = CGSize(width: 0, height: 1)
        clipsToBounds = false
        isAccessibilityElement = true
        accessibilityIdentifier = "map.airport." + airport.code
        accessibilityTraits = .button
        accessibilityLabel = "\(airport.city), \(airport.code)"
        accessibilityValue = weather ?? (saved ? "Saved airport" : nil)
        accessibilityHint = "Opens airport details"
        apply(nil, anchor: .zero)
    }

    func request(at point: CGPoint) -> FlightMapCaption {
        FlightMapCaption(code: code, point: point, width: labelWidth, kind: kind)
    }

    func apply(_ label: CGRect?, anchor: CGPoint) {
        let hitArea = label?.size ?? CGSize(width: 44, height: 44)
        let dx = (label?.midX ?? anchor.x) - anchor.x
        let dy = (label?.midY ?? anchor.y) - anchor.y
        if bounds.size != hitArea { bounds.size = hitArea }
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        let pin = CGPoint(x: middle.x - dx, y: middle.y - dy)
        pinDot.frame = CGRect(x: pin.x - 6, y: pin.y - 6, width: 12, height: 12)
        caption.isHidden = label == nil
        let title = kind == .city && hitArea.width <= 58 ? code : fullText
        if caption.text != title { caption.text = title }
        let height: CGFloat = kind == .city ? 23 : 27
        caption.frame = CGRect(x: 0, y: middle.y - height / 2, width: hitArea.width, height: height)
        caption.layer.cornerRadius = height / 2
        let length = hypot(dx, dy)
        stem.isHidden = length < 46
        if !stem.isHidden {
            stem.bounds = CGRect(x: 0, y: 0, width: length, height: 1)
            stem.center = CGPoint(x: (pin.x + middle.x) / 2, y: (pin.y + middle.y) / 2)
            stem.transform = CGAffineTransform(rotationAngle: atan2(dy, dx))
        }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if super.point(inside: point, with: event) { return true }
        return pinDot.frame.insetBy(dx: -7, dy: -7).contains(point)
    }
}
