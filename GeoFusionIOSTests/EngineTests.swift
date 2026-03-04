import XCTest
@testable import GeoFusionIOS

final class EngineTests: XCTestCase {
    // 11) No consecutive same-unit questions
    func testNoConsecutiveSameUnitQuestions() {
        let units = [
            TestFixtures.makeUnit(id: "A", name: "Aland", capital: "A City"),
            TestFixtures.makeUnit(id: "B", name: "Bland", capital: "B City"),
            TestFixtures.makeUnit(id: "C", name: "Cland", capital: "C City")
        ]

        let engine = QuizEngine(baseSeed: 12345)
        let round = engine.buildRound(scope: .world, units: units, roundCount: 1, previousRoundLastUnitID: nil)

        for idx in 1..<round.questions.count {
            XCTAssertNotEqual(round.questions[idx].unit.id, round.questions[idx - 1].unit.id)
        }
    }

    // 12) China question set includes chineseName when local names exist
    func testChinaDimensionsIncludeChineseNameWhenLocalNamesExist() {
        let engine = QuizEngine(baseSeed: 100)
        let units = TestFixtures.chineseUnits(count: 5)
        let dimensions = engine.dimensions(for: .china, units: units)

        XCTAssertTrue(dimensions.contains(.chineseName))
    }

    // 13) chineseName options contain exactly one correct + three distractors
    func testChineseNameOptionsHaveOneCorrectAndThreeDistractors() throws {
        let engine = QuizEngine(baseSeed: 998)
        let units = TestFixtures.chineseUnits(count: 6)
        let round = engine.buildRound(scope: .china, units: units, roundCount: 3, previousRoundLastUnitID: nil)

        guard let question = round.questions.first(where: { $0.dimension == .chineseName }) else {
            return XCTFail("Expected chineseName question in round")
        }

        XCTAssertEqual(question.chineseNameOptions.count, 4)
        XCTAssertEqual(question.chineseNameOptions.filter(\.isCorrect).count, 1)
        XCTAssertEqual(question.chineseNameOptions.filter { !$0.isCorrect }.count, 3)
    }
}
