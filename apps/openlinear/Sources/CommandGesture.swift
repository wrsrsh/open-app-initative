import SwiftUI

/// Listen on the containing window so a two-finger command gesture can begin
/// over a list, without intercepting a row's regular tap or scrolling.
struct CommandGesture: UIViewRepresentable {
    var action: @MainActor () -> Void

    func makeUIView(context: Context) -> Listener { Listener() }
    func updateUIView(_ view: Listener, context: Context) { view.action = action }

    final class Listener: UIView {
        var action: (@MainActor () -> Void)?
        private lazy var recognizer: UITapGestureRecognizer = {
            let tap = UITapGestureRecognizer(target: self, action: #selector(recognized))
            tap.numberOfTouchesRequired = 2
            tap.cancelsTouchesInView = false
            return tap
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }

        @objc private func recognized() { action?() }
    }
}
