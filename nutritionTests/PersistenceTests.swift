import XCTest
@testable import Nutrition


// Persistence edges that used to lose data silently: a history file
// that no longer decodes, a meal the user emptied on purpose, and the
// theme colors the whole UI is painted with.
final class PersistenceTests: XCTestCase {

    private func scratchURL(_ name: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("zzztest-\(UUID().uuidString)-\(name)")
    }

    func testCorruptHistoryIsMovedAsideNotOverwritten() throws {
        let url = scratchURL("daylog.json")
        try Data("not json".utf8).write(to: url)

        let mgr = DayLogMgr(activeProfileId: "p", fileURL: url)
        XCTAssertTrue(mgr.logs.isEmpty)

        // The unreadable file survives under a .corrupt.json name and the
        // live path is free for the next Log Today.
        let backup = url.deletingPathExtension().appendingPathExtension("corrupt.json")
        XCTAssertEqual(try String(contentsOf: backup), "not json")
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))

        mgr.logToday(profileId: "p", entries: [],
                     totals: DayLogTotals(calories: 1, fat: 0, fiber: 0, netCarbs: 0, protein: 0, cost: 0),
                     vitamins: [], body: DayLogBody(weightLbs: nil, age: nil, activeEnergy: nil))
        XCTAssertEqual(DayLogMgr(activeProfileId: "p", fileURL: url).logs.count, 1)
        XCTAssertEqual(try String(contentsOf: backup), "not json")
    }

    func testMissingHistoryStartsEmpty() {
        XCTAssertTrue(DayLogMgr(activeProfileId: "p", fileURL: scratchURL("none.json")).logs.isEmpty)
    }

    func testEmptiedMealStaysEmptyAcrossReload() {
        let pid = "zzztest-" + UUID().uuidString
        let m = MealIngredientMgr(profileId: pid, profileName: pid)
        m.create(name: "Cheese", amount: 1)
        m.delete(m.mealIngredients[0])
        XCTAssertTrue(m.mealIngredients.isEmpty)

        // A saved empty meal must not be mistaken for "never saved" and
        // reseeded from config.
        let again = MealIngredientMgr(profileId: pid, profileName: pid)
        XCTAssertTrue(again.mealIngredients.isEmpty)
        UserDefaults.standard.removeObject(forKey: "mealIngredient.\(pid)")
    }

    func testDeletedCompositesStayDeletedAcrossReload() {
        let pid = "zzztest-" + UUID().uuidString
        defer {
            UserDefaults.standard.removeObject(forKey: "foodComposite.\(pid)")
            UserDefaults.standard.removeObject(forKey: "foodComposite.migrated.\(pid)")
        }
        let m = FoodCompositeMgr(profileId: pid)
        XCTAssertFalse(m.composites.isEmpty, "a fresh profile gets the default composites")
        m.composites.map { $0.name }.forEach(m.remove(name:))

        XCTAssertTrue(FoodCompositeMgr(profileId: pid).composites.isEmpty)
    }

    func testFreshInstallPersistsItsProfiles() {
        // The per-profile data is keyed by these ids. If the first launch
        // did not save them, the next one would mint new ids and orphan it.
        let d = UserDefaults.standard
        let keys = ["profiles", "activeProfileId", "profile", "didSeedSecondaryProfile.caden",
                    "didFixupCaden.nameAndWeight.v1", "didSetCadenSchofield.v1",
                    "didReseedCadenStaleSeedData.v1"]
        let saved = keys.map { ($0, d.object(forKey: $0)) }
        defer { saved.forEach { d.set($1, forKey: $0) } }
        keys.forEach(d.removeObject(forKey:))

        let first = ProfileMgr()
        let second = ProfileMgr()
        XCTAssertEqual(first.profiles.map { $0.name }, ["Shane", "Caden"])
        XCTAssertEqual(second.profiles, first.profiles)
        XCTAssertEqual(second.activeProfileId, first.activeProfileId)
    }

    func testHealthSampleLandsOnTheProfileItWasRequestedFor() {
        // The query answers later; the user may have switched meanwhile.
        let mgr = ProfileMgr()
        let saved = (mgr.profiles, mgr.activeProfileId)
        defer { (mgr.profiles, mgr.activeProfileId) = saved }
        let asked = Fixtures.ketoProfile(bodyMass: 200)
        let active = Fixtures.ketoProfile(bodyMass: 100)
        mgr.profiles = [asked, active]
        mgr.activeProfileId = active.id

        XCTAssertTrue(mgr.set(\.bodyMass, to: 190, profileId: asked.id))
        XCTAssertEqual(mgr.profiles.map { $0.bodyMass }, [190, 100])
        XCTAssertFalse(mgr.set(\.bodyMass, to: 190, profileId: asked.id), "an unchanged value is not a change")
        XCTAssertFalse(mgr.set(\.bodyMass, to: 1, profileId: "gone"))
    }

    func testMoveAndDeleteFollowTheVisibleRules() {
        let env = SolverEnv(adjustments: [
            Adjustment(name: "Hidden", amount: 1, active: false),
            Adjustment(name: "A", amount: 1),
            Adjustment(name: "B", amount: 1),
            Adjustment(name: "C", amount: 1),
        ])
        let mgr = env.adjustmentMgr

        // On screen: A, B, C. Drag C to the top, then delete the first row.
        mgr.move(from: IndexSet(integer: 2), to: 0, includeInactive: false)
        XCTAssertEqual(mgr.getNames(), ["Hidden", "C", "A", "B"])
        mgr.deleteSet(indexSet: IndexSet(integer: 0), includeInactive: false)
        XCTAssertEqual(mgr.getNames(), ["Hidden", "A", "B"])

        // With inactive rules shown, positions are the stored ones.
        mgr.move(from: IndexSet(integer: 0), to: 3, includeInactive: true)
        XCTAssertEqual(mgr.getNames(), ["A", "B", "Hidden"])
    }

    func testEveryThemeColorHasAColorset() {
        // ColorTheme names a colorset per property; a missing one renders
        // clear and only shows up on the phone.
        for name in ["BlackWhite", "BlackWhiteSecondary", "BlueYellow", "BlueYellowSecondary",
                     "Manual", "ProgressLineBackground", "Black", "Blue", "Green", "Yellow", "Red"] {
            XCTAssertNotNil(UIColor(named: name, in: Bundle(for: MealIngredientMgr.self), compatibleWith: nil),
                            "no colorset named \(name) in the app bundle")
        }
    }
}
