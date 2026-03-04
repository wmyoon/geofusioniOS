import XCTest
@testable import GeoFusionIOS

final class ScoringTests: XCTestCase {
    // 1) Population e<=10% => 100
    func testPopulationScoreWithinTenPercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 110, truth: 100), 100)
    }

    // 2) Population e<=25% => 75
    func testPopulationScoreWithinTwentyFivePercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 125, truth: 100), 75)
    }

    // 3) Population e<=40% => 50
    func testPopulationScoreWithinFortyPercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 140, truth: 100), 50)
    }

    // 4) Population e<=50% => 30
    func testPopulationScoreWithinFiftyPercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 150, truth: 100), 30)
    }

    // 5) Population e>50% => 0
    func testPopulationScoreAboveFiftyPercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 151, truth: 100), 0)
    }

    // 6) Area e<=10% => 100
    func testAreaScoreWithinTenPercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 90, truth: 100), 100)
    }

    // 7) Area e<=25% => 75
    func testAreaScoreWithinTwentyFivePercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 75, truth: 100), 75)
    }

    // 8) Area e>50% => 0
    func testAreaScoreAboveFiftyPercent() {
        XCTAssertEqual(QuizScorer.scoreRelative(guess: 49, truth: 100), 0)
    }

    // 9) Location score inside boundary => 100
    func testLocationInsideBoundaryGetsFullScore() {
        let unit = TestFixtures.makeUnit(id: "TST", name: "Testland", capital: "Test City")
        let question = QuizQuestion(dimension: .location, unit: unit, chineseNameOptions: [])
        let result = QuizScorer.score(
            question: question,
            guessText: "",
            guessedPoint: Point(lat: 5, lng: 5),
            selectedOption: nil,
            hintUsed: false
        )

        XCTAssertEqual(result.rawScore, 100)
    }

    // 10) Capital aliases
    func testPalauAcceptsKororAlias() {
        let question = QuizQuestion(dimension: .capital, unit: TestFixtures.palau, chineseNameOptions: [])
        let result = QuizScorer.score(
            question: question,
            guessText: "Koror",
            guessedPoint: nil,
            selectedOption: nil,
            hintUsed: false
        )

        XCTAssertEqual(result.rawScore, 100)
        XCTAssertTrue(result.isCorrect)
    }

    func testGuangdongAcceptsCantonAlias() {
        let question = QuizQuestion(dimension: .capital, unit: TestFixtures.guangdong, chineseNameOptions: [])
        let result = QuizScorer.score(
            question: question,
            guessText: "Canton",
            guessedPoint: nil,
            selectedOption: nil,
            hintUsed: false
        )

        XCTAssertEqual(result.rawScore, 100)
        XCTAssertTrue(result.isCorrect)
    }
}
