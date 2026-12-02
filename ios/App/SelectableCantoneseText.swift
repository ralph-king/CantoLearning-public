import SwiftUI
import UIKit
import CantoCore

/// Native iPad selection handles, backed by the same occurrence-aware gloss selection.
struct SelectableCantoneseText: UIViewRepresentable {
    let unit: ContentUnit
    let newPointIDs: [String]
    @Binding var selection: TokenSelection?
    var characterMode = false
    @Environment(\.sizeCategory) private var sizeCategory

    func makeUIView(context: Context) -> CantoneseTextView { CantoneseTextView() }

    func updateUIView(_ view: CantoneseTextView, context: Context) {
        // Reading sizeCategory makes SwiftUI update this bridge on Dynamic Type changes.
        _ = sizeCategory
        view.configure(unit: unit, newPointIDs: newPointIDs, selection: selection, characterMode: characterMode)
        view.onSelectionChange = { selection = $0 }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CantoneseTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        return CGSize(width: width, height: ceil(uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height))
    }
}

@MainActor
final class CantoneseTextView: UITextView, UITextViewDelegate, UIGestureRecognizerDelegate {
    var onSelectionChange: ((TokenSelection?) -> Void)?
    private(set) var tokenMap: TokenTextMap?
    private(set) var semanticSelection: TokenSelection?
    private var displayedUnit: ContentUnit?
    private var displayedPoints: [String] = []
    private var displayedFont: UIFont?
    private var updating = false
    private var characterMode = false

    init() {
        super.init(frame: .zero, textContainer: nil)
        isEditable = false
        isSelectable = true
        isScrollEnabled = false
        backgroundColor = .clear
        textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 12, right: 0)
        textContainer.lineFragmentPadding = 0
        adjustsFontForContentSizeCategory = true
        textDragInteraction?.isEnabled = false
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        delegate = self
        accessibilityHint = "Tap a word, then drag the selection handles to include a phrase. Contextual meanings appear below."
        let tap = UITapGestureRecognizer(target: self, action: #selector(selectTappedWord(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("Use init()") }

    func configure(unit: ContentUnit, newPointIDs: [String], selection: TokenSelection?, characterMode: Bool = false) {
        self.characterMode = characterMode
        updating = true
        defer { updating = false }
        let font = UIFont.preferredFont(forTextStyle: .title2, compatibleWith: traitCollection)
        let contentChanged = displayedUnit != unit
        let selectionChanged = semanticSelection != selection
        if contentChanged || displayedPoints != newPointIDs || displayedFont != font {
            let previousRange = selectedRange
            tokenMap = TokenTextMap(unit: unit)
            displayedUnit = unit
            displayedPoints = newPointIDs
            displayedFont = font
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 10
            let styled = NSMutableAttributedString(string: unit.text, attributes: [
                .font: font, .foregroundColor: UIColor.label, .paragraphStyle: paragraph
            ])
            let bold = UIFont(descriptor: font.fontDescriptor.withSymbolicTraits(.traitBold) ?? font.fontDescriptor, size: font.pointSize)
            for span in unit.spans where span.learningPointIDs.contains(where: newPointIDs.contains) {
                if let range = tokenMap?.range(for: TokenSelection(start: span.start, end: span.end)) {
                    styled.addAttribute(.font, value: bold, range: range)
                }
            }
            attributedText = styled
            accessibilityIdentifier = "text.\(unit.id)"
            if !contentChanged, previousRange.location <= styled.length,
               previousRange.length <= styled.length - previousRange.location { selectedRange = previousRange }
            paintSelection(selection)
            invalidateIntrinsicContentSize()
        }
        // A phrase-menu/button action moves the native handles. A native drag already
        // has the same semantic range: never reset its text or selection mid-gesture.
        if selectionChanged || contentChanged {
            paintSelection(selection)
            if let selection, let range = tokenMap?.range(for: selection) {
                selectedRange = range
            } else {
                // Clear the native range without synchronously changing the responder
                // chain during SwiftUI's update pass (which can stall text interaction).
                selectedTextRange = nil
            }
        }
    }

    private func paintSelection(_ selection: TokenSelection?) {
        semanticSelection = selection
        let all = NSRange(location: 0, length: textStorage.length)
        textStorage.beginEditing()
        textStorage.removeAttribute(.backgroundColor, range: all)
        textStorage.removeAttribute(.underlineStyle, range: all)
        if let selection, let range = tokenMap?.range(for: selection) {
            textStorage.addAttributes([.backgroundColor: UIColor.systemYellow.withAlphaComponent(0.3),
                                       .underlineStyle: NSUnderlineStyle.single.rawValue], range: range)
        }
        textStorage.endEditing()
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        guard !updating, let next = characterMode ? tokenMap?.selection(covering: selectedRange, characterMode: true) : tokenMap?.unifiedSelection(covering: selectedRange), next != semanticSelection else { return }
        updating = true
        paintSelection(next)
        updating = false
        onSelectionChange?(next)
    }

    @objc private func selectTappedWord(_ gesture: UITapGestureRecognizer) {
        guard let next = selection(at: gesture.location(in: self)),
              let range = tokenMap?.range(for: next) else { return }
        becomeFirstResponder()
        selectedRange = range
        // UITextView may coalesce delegate notifications; publish tap selection explicitly.
        textViewDidChangeSelection(self)
    }

    /// Hit-test the actual laid-out token rectangles, including wrapped lines.
    /// Character insertion positions can resolve to a neighbouring caret/empty rect.
    func selection(at point: CGPoint) -> TokenSelection? {
        guard let tokenMap else { return nil }
        for range in characterMode ? tokenMap.characterRanges : tokenMap.ranges {
            guard let start = position(from: beginningOfDocument, offset: range.location),
                  let end = position(from: start, offset: range.length),
                  let nativeRange = textRange(from: start, to: end) else { continue }
            if selectionRects(for: nativeRange).contains(where: { $0.rect.width > 0 && $0.rect.contains(point) }) {
                return tokenMap.selection(covering: range, characterMode: characterMode)
            }
        }
        return nil
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // UIKit's text interaction uses private recognizer classes, not necessarily
        // UITapGestureRecognizer. Our single tap must coexist with that interaction.
        true
    }
}
