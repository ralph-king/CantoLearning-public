import UIKit
import CantoCore
import XCTest
@testable import CantoLearning

final class TextSelectionTests: XCTestCase {
    @MainActor func testCharacterTapSelectsSixWithoutExpandingToTheWholeClockWord() throws {
        let unit = try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.first { $0.id == "p.paragraph.v1" })
        let view = CantoneseTextView()
        view.configure(unit: unit, newPointIDs: [], selection: nil, characterMode: true)
        view.frame = CGRect(origin: .zero, size: view.sizeThatFits(CGSize(width: 756, height: 2000)))
        view.layoutIfNeeded()
        let index = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "六點" })
        let location = try XCTUnwrap(view.tokenMap).ranges[index].location
        let start = try XCTUnwrap(view.position(from: view.beginningOfDocument, offset: location))
        let end = try XCTUnwrap(view.position(from: start, offset: 1))
        let native = try XCTUnwrap(view.textRange(from: start, to: end))
        let rect = try XCTUnwrap(view.selectionRects(for: native).first { $0.rect.width > 0 }).rect
        let selected = try XCTUnwrap(view.selection(at: CGPoint(x: rect.midX, y: rect.midY)))
        XCTAssertEqual(selected.surface(in: unit), "六")
        XCTAssertEqual(LocalCharacterLookup.meaning(for: selected, in: unit)?.english, "six")
        view.selectedRange = NSRange(location: location, length: 1)
        view.textViewDidChangeSelection(view)
        XCTAssertEqual(view.semanticSelection?.surface(in: unit), "六")
    }
    @MainActor func testTapHitTestingUsesLaidOutTokenRectsOnEveryLine() throws {
        let unit = try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.first { $0.id == "p.connected.v1" })
        let view = CantoneseTextView()
        view.configure(unit: unit, newPointIDs: [], selection: nil)
        for width in [756.0, 180.0] {
            view.frame = CGRect(origin: .zero, size: view.sizeThatFits(CGSize(width: width, height: 2000)))
            view.layoutIfNeeded()
            for (index, range) in try XCTUnwrap(view.tokenMap).ranges.enumerated() {
                let start = try XCTUnwrap(view.position(from: view.beginningOfDocument, offset: range.location))
                let end = try XCTUnwrap(view.position(from: start, offset: range.length))
                let native = try XCTUnwrap(view.textRange(from: start, to: end))
                let rects = view.selectionRects(for: native).filter { $0.rect.width > 0 }
                XCTAssertFalse(rects.isEmpty)
                for rect in rects {
                    XCTAssertEqual(view.selection(at: CGPoint(x: rect.rect.midX, y: rect.rect.midY)),
                                   TokenSelection(start: index, end: index + 1))
                }
            }
            XCTAssertNil(view.selection(at: CGPoint(x: 10, y: -10)))
            XCTAssertNil(view.selection(at: CGPoint(x: width + 10, y: 20)))
        }
    }

    @MainActor func testNativeSelectionUpdatesGlossWithoutResettingDragRange() throws {
        let unit = try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.first { $0.id == "p.connected.v1" })
        let view = CantoneseTextView()
        view.configure(unit: unit, newPointIDs: [], selection: nil)
        XCTAssertFalse(view.isEditable)
        XCTAssertTrue(view.isSelectable)
        XCTAssertFalse(view.isScrollEnabled)
        let start = try XCTUnwrap(unit.tokens.firstIndex { $0.text == "好耐" })
        let phrase = TokenSelection(start: start, end: start + 2)
        let native = try XCTUnwrap(view.tokenMap?.range(for: phrase))
        let partial = NSRange(location: native.location + 1, length: native.length - 2)
        var published: TokenSelection?
        view.onSelectionChange = { published = $0 }
        view.selectedRange = partial
        view.textViewDidChangeSelection(view)
        XCTAssertEqual(published?.surface(in: unit), "耐冇")
        XCTAssertNil(published?.cachedSpan(in: unit), "A partial phrase must not inherit the whole phrase's meaning")
        view.configure(unit: unit, newPointIDs: [], selection: published)
        XCTAssertEqual(view.selectedRange, partial, "SwiftUI feedback must not reset a live native drag")
        XCTAssertEqual(view.semanticSelection, published)
        view.selectedRange = native
        view.textViewDidChangeSelection(view)
        XCTAssertEqual(published, phrase)
        XCTAssertEqual(published?.cachedSpan(in: unit)?.english, "haven't seen each other for a long time")
        let smaller = TokenSelection(start: start, end: start + 1)
        view.configure(unit: unit, newPointIDs: [], selection: smaller)
        XCTAssertEqual(view.selectedRange, view.tokenMap?.range(for: smaller))
        view.configure(unit: unit, newPointIDs: [], selection: nil)
        XCTAssertEqual(view.selectedRange.length, 0)
        XCTAssertNil(view.semanticSelection)
        XCTAssertEqual(view.text, unit.text)
    }

    @MainActor func testSelectionSurvivesWrappingAndWidthChanges() throws {
        let unit = try XCTUnwrap(BundledLessonProvider().loadLibrary().lessons[0].units.first { $0.id == "p.connected.v1" })
        let selection = TokenSelection(start: 0, end: unit.tokens.count)
        let view = CantoneseTextView()
        view.configure(unit: unit, newPointIDs: [], selection: selection)
        let range = view.selectedRange
        for width in [180.0, 700.0, 240.0] {
            let size = view.sizeThatFits(CGSize(width: width, height: 2000))
            view.frame = CGRect(x: 0, y: 0, width: width, height: size.height)
            view.layoutIfNeeded()
            view.configure(unit: unit, newPointIDs: [], selection: selection)
            XCTAssertEqual(view.selectedRange, range)
            XCTAssertEqual(view.semanticSelection?.surface(in: unit), unit.text)
            if width == 180 {
                let nativeRange = try XCTUnwrap(view.selectedTextRange)
                XCTAssertGreaterThan(view.selectionRects(for: nativeRange).count, 1)
            }
        }
    }
}
