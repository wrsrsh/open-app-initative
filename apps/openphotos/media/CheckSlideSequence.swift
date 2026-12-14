import Foundation

@main struct CheckSlideSequence {
    static func main() {
        let visible: Set<String> = ["bird", "sun", "moon", "ridge"]
        let saved = ["bird", "hidden", "sun", "deleted", "moon"]
        precondition(SlideSequence.merging(["bird", "sun", "moon"], into: saved, visible: visible) == saved)
        precondition(SlideSequence.merging(["sun", "moon", "bird", "ridge"], into: saved, visible: visible)
                     == ["sun", "hidden", "moon", "deleted", "bird", "ridge"])
        precondition(SlideSequence.merging(["moon"], into: saved, visible: visible) == ["moon", "hidden", "deleted"])
        precondition(SlideSequence.merging([], into: saved, visible: visible) == ["hidden", "deleted"])
        precondition(SlideSequence.merging(["sun", "bird"], into: [], visible: visible) == ["sun", "bird"])
        print("Memory ordering passed for new, unchanged, reordered, extended and reduced slideshows")
    }
}
