import SwiftUI


// Meal-cost breakdown. Pushed from the $ icon in the MealList
// compact toolbar. Lists every meal ingredient by how much it
// contributes to the meal's cost, most expensive first, so the
// user can see what's actually driving the grocery bill.
//
// The rows and their math come from mealCostRows (MealIngredient.swift),
// which shares mealRowCost with the daily summary's total.
//
// Ingredients without pricing (totalGrams == 0) contribute 0 and
// sort to the bottom — they're shown so the user knows they're
// unpriced rather than silently dropped. All rows render in the
// primary text color (no active/inactive distinction here).
struct IngredientCostDetail: View {

    @Environment(\.presentationMode) var presentationMode
    @EnvironmentObject var ingredientMgr: IngredientMgr
    @EnvironmentObject var mealIngredientMgr: MealIngredientMgr
    @EnvironmentObject var foodMgr: FoodMgr
    @EnvironmentObject var profileMgr: ProfileMgr


    var body: some View {
        let rows = mealCostRows(mealIngredientMgr.mealIngredients,
                                MealResolver(ingredientMgr: ingredientMgr,
                                             foodMgr: foodMgr,
                                             profile: profileMgr.profile))
        let total = rows.reduce(0) { $0 + $1.cost }

        List {
            ForEach(rows, id: \.mealIngredient.id) { row in
                HStack {
                    Text(row.mealIngredient.name)
                      .font(.callout)
                    Spacer()
                    Text(dollars(row.cost))
                      .font(.caption)
                }
                  .foregroundColor(Color.theme.blackWhite)
            }
        }
          .listStyle(.plain)
          .navigationTitle("Meal Cost  \(dollars(total))")
          .navigationBarTitleDisplayMode(.inline)
          .toolbar {
              ToolbarItem(placement: .primaryAction) {
                  Button("Done") {
                      presentationMode.wrappedValue.dismiss()
                  }
                    .foregroundColor(Color.theme.blueYellow)
              }
          }
    }


    private func dollars(_ v: Double) -> String {
        String(format: "$%.2f", v)
    }
}
