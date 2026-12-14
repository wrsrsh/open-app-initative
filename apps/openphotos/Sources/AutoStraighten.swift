import UIKit
import Vision

enum AutoStraighten {
    /// Analyze an edited preview so quarter turns, mirroring, previous manual
    /// rotation, perspective adjustments and crop selection all carry through.
    static func angle(in photo: UIImage, edit: Adjustment) async -> Double? {
        await Task.detached(priority: .userInitiated) {
            guard let bitmap = PhotoRenderer.rendered(photo, edit: edit)?.cgImage else { return nil as Double? }
            let request = VNDetectHorizonRequest()
            do {
                try VNImageRequestHandler(cgImage: bitmap, options: [:]).perform([request])
                guard let line = request.results?.first, line.confidence > 0.15 else { return nil }
                let transform = line.transform
                return HorizonAngle.adjusted(current: edit.angle, a: transform.a, b: transform.b)
            } catch {
                return nil
            }
        }.value
    }
}
