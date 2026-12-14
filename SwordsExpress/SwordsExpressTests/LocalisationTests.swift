import XCTest
@testable import SwordsExpress

@MainActor
final class LocalisationTests: XCTestCase {
    private let languages = ["de", "es", "fr", "ga", "it", "nl", "pl", "pt-PT", "ro", "uk"]

    private func strings(_ table: String, _ language: String) throws -> [String: String] {
        let url = try XCTUnwrap(
            Bundle.main.url(forResource: table, withExtension: "strings", subdirectory: nil, localization: language),
            "\(table) \(language)"
        )
        return try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
    }

    func testEveryLanguageHasTheSameStrings() throws {
        for table in ["Localizable", "Fares", "InfoPlist"] {
            let reference = Set(try strings(table, "de").keys)
            XCTAssertFalse(reference.isEmpty)
            for language in languages {
                XCTAssertEqual(Set(try strings(table, language).keys), reference, "\(table) \(language)")
            }
        }
    }

    /// The text in fares.json is looked up at runtime, so the compiler can't tell when a translation is missing.
    func testEveryTextInFaresIsTranslated() throws {
        let data = try Data(contentsOf: XCTUnwrap(Bundle.main.url(forResource: "fares", withExtension: "json")))
        let payload = try JSONDecoder().decode(FaresPayload.self, from: data)
        let types = payload.fareTypes
        let categories = [types.Cash, types.Leap, types.Taxsaver ?? [:]].flatMap(\.values)
        let groups = categories.flatMap { $0.groups ?? [] }
        let texts = payload.metadata.notes.flatMap { [$0.title, $0.body] }
            + categories.compactMap(\.information)
            + groups.map(\.name)
            + groups.flatMap(\.fares).flatMap { [$0.label, $0.description].compactMap { $0 } }
        for language in languages {
            let table = try strings("Fares", language)
            for text in Set(texts) { XCTAssertNotNil(table[text], "\(language): \(text)") }
        }
    }
}
