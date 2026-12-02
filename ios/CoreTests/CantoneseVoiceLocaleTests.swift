import XCTest
@testable import CantoCore

final class CantoneseVoiceLocaleTests: XCTestCase {
    func testEquivalentHongKongCantoneseTagsAreAccepted() {
        for code in ["zh-HK", "ZH-hk", "zh_HK", "zh-Hant-HK", "yue-HK", "yue_Hant_HK", "zh-yue-HK", "zh-yue-Hant-HK"] {
            XCTAssertTrue(CantoneseVoiceLocale.accepts(code), code)
        }
    }
    func testMandarinAmbiguousAndOtherRegionalVoicesAreRejected() {
        for code in ["", "zh", "yue", "zh-Hant", "zh-CN", "zh-TW", "cmn-HK", "en-HK", "yue-CN", "zh-HK-extra", "not-zh-HK", " zh-HK"] {
            XCTAssertFalse(CantoneseVoiceLocale.accepts(code), code)
        }
    }
}
