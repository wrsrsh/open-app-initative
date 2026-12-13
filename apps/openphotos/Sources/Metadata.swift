import Foundation
import ImageIO
import MapKit
import SwiftUI

struct CameraFacts: Codable, Hashable, Sendable {
    let camera: String?
    let lens: String?
    let aperture: Double?
    let exposure: Double?
    let compensation: Double?
    let iso: Int?
    let focalLength: Double?

    init(properties: [CFString: Any]) {
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let model = tiff?[kCGImagePropertyTIFFModel] as? String
        let manufacturer = tiff?[kCGImagePropertyTIFFMake] as? String
        if let model, let manufacturer, !model.localizedCaseInsensitiveContains(manufacturer) {
            camera = manufacturer + " " + model
        } else { camera = model ?? manufacturer }
        lens = exif?[kCGImagePropertyExifLensModel] as? String
        aperture = (exif?[kCGImagePropertyExifFNumber] as? NSNumber)?.doubleValue
        exposure = (exif?[kCGImagePropertyExifExposureTime] as? NSNumber)?.doubleValue
        compensation = (exif?[kCGImagePropertyExifExposureBiasValue] as? NSNumber)?.doubleValue
        iso = (exif?[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber])?.first?.intValue
        focalLength = (exif?[kCGImagePropertyExifFocalLength] as? NSNumber)?.doubleValue
    }
    var values: [String] {
        var speed = "–"
        if let exposure, exposure > 0 {
            speed = exposure >= 1 ? String(format: "%.1g s", exposure) : String(format: "1/%.0f s", 1 / exposure)
        }
        return [
            iso.map { "ISO \($0)" } ?? "–",
            focalLength.map { String(format: "%.0f mm", $0) } ?? "–",
            compensation.map { String(format: "%.1f ev", $0) } ?? "–",
            aperture.map { String(format: "ƒ/%.1f", $0) } ?? "–",
            speed
        ]
    }
}

struct PlaceCoordinate: Codable, Hashable, Sendable {
    var latitude: Double
    var longitude: Double

    init(_ point: CLLocationCoordinate2D) {
        latitude = point.latitude
        longitude = point.longitude
    }

    init?(properties: [CFString: Any]) {
        guard let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any],
              let lat = gps[kCGImagePropertyGPSLatitude] as? NSNumber,
              let lon = gps[kCGImagePropertyGPSLongitude] as? NSNumber,
              let ns = gps[kCGImagePropertyGPSLatitudeRef] as? String,
              let ew = gps[kCGImagePropertyGPSLongitudeRef] as? String else { return nil }
        let reading = CLLocationCoordinate2D(latitude: abs(lat.doubleValue) * (ns == "S" ? -1 : 1),
                                            longitude: abs(lon.doubleValue) * (ew == "W" ? -1 : 1))
        guard CLLocationCoordinate2DIsValid(reading), ["N", "S"].contains(ns), ["E", "W"].contains(ew) else { return nil }
        self.init(reading)
    }
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var summary: String { String(format: "%.3f°, %.3f°", latitude, longitude) }
}

extension Photo {
    var timeZone: TimeZone { zoneID.flatMap(TimeZone.init(identifier:)) ?? .current }
    var dateTime: String {
        format(.dateTime.weekday(.wide)) + " • " + format(.dateTime.month(.abbreviated).day().year()) + " • " + clockTime
    }
    var clockTime: String { format(.dateTime.hour().minute()) }
    // Use the same grouping key for equal wall-clock months in different time zones.
    func periodStart(yearOnly: Bool) -> Date {
        var local = Calendar.current
        local.timeZone = timeZone
        let parts = local.dateComponents(yearOnly ? [.year] : [.year, .month], from: captured)
        return Calendar.current.date(from: parts) ?? captured
    }
    func format(_ pattern: Date.FormatStyle) -> String {
        var local = pattern
        local.timeZone = timeZone
        return captured.formatted(local)
    }
    mutating func readMetadata(_ meta: [CFString: Any]) {
        cameraFacts = CameraFacts(properties: meta)
        coordinate = PlaceCoordinate(properties: meta)
        if let coordinate { location = coordinate.summary }
        guard let exif = meta[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let timestamp = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        if let offset = exif[kCGImagePropertyExifOffsetTimeOriginal] as? String,
           let zone = TimeZone(identifier: "GMT" + offset) {
            formatter.timeZone = zone
            zoneID = zone.identifier
        }
        captured = formatter.date(from: timestamp) ?? captured
    }
}

struct ZoneEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var zone: String
    @State private var query = ""
    var body: some View {
        let names = TimeZone.knownTimeZoneIdentifiers.filter {
            query.isEmpty || $0.replacingOccurrences(of: "_", with: " ").localizedStandardContains(query)
        }
        List(names, id: \.self) { name in
            Button {
                zone = name
                dismiss()
            } label: {
                HStack {
                    Text(name.replacingOccurrences(of: "_", with: " ")).foregroundStyle(.primary)
                    Spacer()
                    if name == zone { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                }
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        .navigationTitle("Time Zone").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "City or time zone")
    }
}

struct GeoPreview: View {
    let name: String
    let point: PlaceCoordinate
    @State private var displayMap = false
    var body: some View {
        if displayMap {
            Map(initialPosition: .region(MKCoordinateRegion(
                center: point.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
            ))) {
                Marker(name, coordinate: point.coordinate)
            }
            .frame(height: 185).clipShape(.rect(cornerRadius: 18))
        } else {
            Button("View on Map", systemImage: "map") { displayMap = true }.buttonStyle(.glass)
                .accessibilityIdentifier("place.map")
        }
    }
}
