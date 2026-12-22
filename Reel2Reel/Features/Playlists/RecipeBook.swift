import SwiftUI
import SwiftData

/// A recipe stores the controls and the resolved artists, never the resulting queue.
struct SavedRecipe: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let settings: ReelRecipe
    let prompt: String

    init(name: String, settings: ReelRecipe, prompt: String) {
        id = UUID()
        self.name = name
        self.settings = settings
        self.prompt = settings.kind == .friends ? prompt : ""
    }

    static let key = "smartReelRecipes.v1"

    static func read(_ defaults: UserDefaults = .standard) -> [Self] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Self].self, from: data)) ?? []
    }

    static func store(_ recipes: [Self], in defaults: UserDefaults = .standard) throws {
        defaults.set(try JSONEncoder().encode(recipes), forKey: key)
    }
}

struct RecipeControls: View {
    let draft: SmartDraft
    @Environment(\.modelContext) private var context
    @State private var recipes = SavedRecipe.read()
    @State private var naming = false
    @State private var name = ""
    @State private var removing: SavedRecipe?

    var body: some View {
        Menu("Recipes") {
            Button("Save Recipe…") {
                name = draft.recipe.kind.rawValue
                naming = true
            }
            if !recipes.isEmpty {
                Section("Load recipe") {
                    ForEach(recipes) { saved in
                        Button(saved.name) {
                            draft.choose(saved.settings.kind)
                            draft.recipe = saved.settings
                            if saved.settings.kind == .friends { draft.prompt = saved.prompt }
                            draft.result = nil
                            draft.ids = []
                            draft.note = nil
                            draft.message = nil
                            if saved.settings.kind != .friends || !saved.settings.artistNames.isEmpty {
                                draft.make(container: context.container)
                            }
                        }
                    }
                }
                Menu("Delete Recipe") {
                    ForEach(recipes) { saved in
                        Button(saved.name) { removing = saved }
                    }
                }
            }
        }
        .frame(width: 120)
        .disabled(draft.job != nil)
        .alert("Save recipe", isPresented: $naming) {
            TextField("Recipe name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
                update(recipes + [SavedRecipe(name: label, settings: draft.recipe, prompt: draft.prompt)])
            }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } message: {
            Text("Give these settings a name. Loading them creates a fresh selection and leaves saved reels untouched.")
        }
        .alert("Delete recipe?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
               presenting: removing) { saved in
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { update(recipes.filter { $0.id != saved.id }) }
        } message: { saved in
            Text("Remove “\(saved.name)” from Recipes? Your saved reels will stay on the shelf.")
        }
    }

    private func update(_ next: [SavedRecipe]) {
        do {
            try SavedRecipe.store(next)
            recipes = next
        } catch { draft.message = error.localizedDescription }
    }
}
