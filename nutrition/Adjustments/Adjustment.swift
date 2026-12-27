import Foundation

class AdjustmentMgr: ObservableObject {

    // The profile this manager is currently bound to. All persistence
    // is namespaced by this id via `storageKey`.
    private(set) var profileId: String

    private var storageKey: String { "adjustment.\(profileId)" }

    // Persistence codec. Built per use because storageKey re-points
    // when the profile switches. On decode failure the store backs up
    // the blob under "<key>.corrupt" and loudly logs before we reseed.
    private var store: UserDefaultsStore<[Adjustment]> {
        UserDefaultsStore(key: storageKey)
    }


    @Published var adjustments: [Adjustment] = [] {
        didSet {
            serialize()
        }
    }


    // Per-profile init. Adjustment rules are stored per profile under
    // "adjustment.<profileId>" so switching profile swaps rule sets.
    // On first load for a given profile we one-time migrate from the
    // legacy unkeyed "adjustment" UserDefaults entry (the legacy key
    // is left intact as a safety net). If no stored data exists for
    // the profile (and no legacy data to migrate), the same default
    // seeds the original init used are applied.
    init(profileId: String) {
        self.profileId = profileId
        loadForCurrentProfile()
    }


    // Re-bind this manager to a different profile and reload its
    // adjustments from per-profile storage (or seed/migrate as needed).
    func reload(forProfileId newId: String) {
        self.profileId = newId
        loadForCurrentProfile()
    }


    // Load adjustments for `profileId`. Order:
    //   1. Try the per-profile key.
    //   2. If empty and not yet migrated, try the legacy "adjustment"
    //      key, adopt it as the per-profile data, mark migrated, and
    //      persist forward under the per-profile key.
    //   3. If still empty, apply the original default seeds.
    private func loadForCurrentProfile() {
        if let savedItems = store.load() {
            self.adjustments = savedItems
            return
        }

        let migratedFlagKey = "adjustment.migrated.\(profileId)"
        let legacyConsumedKey = "adjustment.legacyConsumed"
        if !UserDefaults.standard.bool(forKey: migratedFlagKey) {
            UserDefaults.standard.set(true, forKey: migratedFlagKey)
            // Only the FIRST profile to load post-refactor consumes
            // the legacy unkeyed data; later profiles fall through to
            // the default seed below.
            if !UserDefaults.standard.bool(forKey: legacyConsumedKey),
               let legacyItems = UserDefaultsStore<[Adjustment]>(key: "adjustment").load() {
                self.adjustments = legacyItems   // didSet -> serialize() writes to storageKey
                UserDefaults.standard.set(true, forKey: legacyConsumedKey)
                return
            }
        }

        // No stored or legacy data — seed defaults (matches original init).
        // adjustments.append(Adjustment(name: "Dubliner Cheese", amount: 5, constraints: true, maximum: 100))
        // adjustments.append(Adjustment(name: "Sardines (H2O)", amount: 1, group: "fish", constraints: true, maximum: 2))
        // adjustments.append(Adjustment(name: "Sardines (SB)", amount: 1, group: "fish", constraints: true, maximum: 2))
        // adjustments.append(Adjustment(name: "Sardines (LS)", amount: 1, group: "fish", constraints: true, maximum: 2))
        // adjustments.append(Adjustment(name: "Sardines (LS L)", amount: 1, group: "fish", constraints: true, maximum: 2))
        // adjustments.append(Adjustment(name: "Mack (SB)", amount: 1, group: "fish", constraints: true, maximum: 2))
        // adjustments.append(Adjustment(name: "Mack (Smk)", amount: 1, group: "fish", constraints: true, maximum: 2))
        // adjustments.append(Adjustment(name: "Eggs", amount: 1, constraints: true, maximum: 7))

        var seeded: [Adjustment] = []
        seeded.append(Adjustment(name: "String Cheese", amount: 1, constraints: true, maximum: 8))
        // seeded.append(Adjustment(name: "Broccoli", amount: 10, group: "vegefat", constraints: true, maximum: 250))
        // seeded.append(Adjustment(name: "Cauliflower", amount: 10, group: "vegefat", constraints: true, maximum: 100))
        // seeded.append(Adjustment(name: "Extra Virgin Olive Oil", amount: 0.5, constraints: true, maximum: 2))
        seeded.append(Adjustment(name: "Pumpkin Seeds", amount: 5, group: "vegefat"))
        // seeded.append(Adjustment(name: "Macadamia Nuts", amount: 5, group: "vegefat", constraints: true, maximum: 100))
        self.adjustments = seeded
    }


    func serialize() {
        store.save(adjustments)
    }


    func create(name: String,
                amount: Double,
                group: String = "",
                active: Bool = true) {
        let adjustment = Adjustment(name: name, amount: amount, group: group, active: active)
        adjustments.append(adjustment)
    }


    func getAll(includeInactive: Bool = false) -> [Adjustment] {
        if includeInactive {
            return adjustments
        }
        return adjustments.filter({ $0.active == true })
    }


    func getByName(name: String) -> Adjustment? {
        if let index = adjustments.firstIndex(where: { $0.name == name }) {
            return adjustments[index]
        }

        return nil
    }


    func getNames() -> [String] {
        return adjustments.map { $0.name }
    }


    func update(_ adjustment: Adjustment) {
        if let index = adjustments.firstIndex(where: { $0.id == adjustment.id }) {
            adjustments[index] = adjustment
        }
    }


    func deactivate(_ name: String) {
        if let index = adjustments.firstIndex(where: { $0.name == name }) {
            if adjustments[index].active {
                adjustments[index] = adjustments[index].toggleActive()
            }
        }
    }


    func inactiveIngredientsExist() -> Bool {
        let inactiveIngredients = adjustments.filter({ $0.active == false })
        return inactiveIngredients.count > 0
    }


    func toggleActive(_ adjustment: Adjustment) {
        if let index = adjustments.firstIndex(where: { $0.id == adjustment.id }) {
            adjustments[index] = adjustment.toggleActive()
        }
    }


    // `from`/`to` are positions in getAll(includeInactive:), the list on
    // screen. Hidden inactive rules keep their places; the visible ones
    // are reordered around them.
    func move(from: IndexSet, to: Int, includeInactive: Bool) {
        var shown = getAll(includeInactive: includeInactive)
        shown.move(fromOffsets: from, toOffset: to)
        var next = shown.makeIterator()
        adjustments = adjustments.map { includeInactive || $0.active ? next.next()! : $0 }
    }


    func deleteSet(indexSet: IndexSet, includeInactive: Bool) {
        let shown = getAll(includeInactive: includeInactive)
        let ids = Set(indexSet.map { shown[$0].id })
        adjustments.removeAll { ids.contains($0.id) }
    }


    func delete(_ adjustment: Adjustment) {
        if let index = adjustments.firstIndex(where: { $0.id == adjustment.id }) {
            adjustments.remove(at: index)
        }
    }
}


struct Adjustment: Codable, Identifiable {
    var id: String
    var name: String
    var amount: Double

    var group: String

    var constraints : Bool
    var maximum: Double
    var active: Bool


    init(id: String = UUID().uuidString, name: String, amount: Double, group: String = "", constraints: Bool = false, maximum: Double = 0, active: Bool = true) {
        self.id = id
        self.name = name
        self.amount = amount
        self.group = group
        self.constraints = constraints
        self.maximum = maximum
        self.active = active
    }


    func toggleActive() -> Adjustment {
        return Adjustment(id: id, name: name, amount: amount, group: group, constraints: constraints, maximum: maximum, active: !active)
    }
}
