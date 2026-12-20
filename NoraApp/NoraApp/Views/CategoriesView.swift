import SwiftData
import SwiftUI

struct CategoriesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MacroCategory.sortOrder) private var macroCategories: [MacroCategory]
    @Query(sort: \SubCategory.sortOrder) private var subCategories: [SubCategory]

    @State private var editor: CategoryEditor?
    @State private var editorName = ""
    @State private var errorMessage: String?

    private var activeMacroCategories: [MacroCategory] {
        macroCategories.filter { !$0.isArchived }
    }

    private var archivedMacroCategories: [MacroCategory] {
        macroCategories.filter(\.isArchived)
    }

    var body: some View {
        List {
            Section {
                Button {
                    present(.newMacro)
                } label: {
                    Label("Nuova macrocategoria", systemImage: "plus")
                }
                .pocketlyListRowCard()
            }

            ForEach(activeMacroCategories) { macroCategory in
                Section {
                    macroRow(macroCategory)

                    let children = activeSubCategories(for: macroCategory)
                    if children.isEmpty {
                        Text("Nessuna sottocategoria")
                            .foregroundStyle(PocketlyUI.secondaryText)
                            .pocketlyListRowCard()
                    } else {
                        ForEach(children) { subCategory in
                            subCategoryRow(subCategory)
                        }
                    }

                    Button {
                        present(.newSubCategory(macroCategory.id))
                    } label: {
                        Label("Nuova sottocategoria", systemImage: "plus")
                    }
                    .pocketlyListRowCard()
                }
            }

            if !archivedMacroCategories.isEmpty {
                Section("Archiviate") {
                    ForEach(archivedMacroCategories) { category in
                        Text(category.name)
                            .foregroundStyle(PocketlyUI.secondaryText)
                            .pocketlyListRowCard()
                    }
                }
            }
        }
        .pocketlyListStyle()
        .navigationTitle("Categorie")
        .alert("Modifica non salvata", isPresented: Binding(
            get: { editor == nil && errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) { Button("OK", role: .cancel) { errorMessage = nil } } message: { Text(errorMessage ?? "") }
        .sheet(item: $editor, onDismiss: { errorMessage = nil }) { editor in
            NavigationStack {
                Form {
                    Section {
                        LabeledContent("Nome") {
                            TextField("Categoria", text: $editorName).multilineTextAlignment(.trailing)
                        }
                    }

                    if let errorMessage {
                        Section {
                            Text(errorMessage)
                                .foregroundStyle(PocketlyUI.expenseRed)
                        }
                    }
                }
                .pocketlyFormStyle()
                .navigationTitle(editor.title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Annulla") {
                            self.editor = nil
                        }
                    }

                    ToolbarItem(placement: .confirmationAction) {
                        Button("Salva") {
                            save(editor)
                        }
                    }
                }
            }
        }
    }

    private func macroRow(_ category: MacroCategory) -> some View {
        HStack {
            Text(category.name)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Menu {
                Button("Rinomina") {
                    present(.renameMacro(category.id))
                }
                Button("Archivia", role: .destructive) {
                    archive(category)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
        .pocketlyListRowCard()
    }

    private func subCategoryRow(_ category: SubCategory) -> some View {
        HStack {
            Text(category.name)
                .font(.subheadline.weight(.medium))
            Spacer()
            Menu {
                Button("Rinomina") {
                    present(.renameSubCategory(category.id))
                }
                Button("Archivia", role: .destructive) {
                    archive(category)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
        .padding(.leading, 12)
        .pocketlyListRowCard()
    }

    private func activeSubCategories(for macroCategory: MacroCategory) -> [SubCategory] {
        subCategories.filter {
            !$0.isArchived && $0.macroCategory.id == macroCategory.id
        }
    }

    private func present(_ editor: CategoryEditor) {
        editorName = initialName(for: editor)
        errorMessage = nil
        self.editor = editor
    }

    private func initialName(for editor: CategoryEditor) -> String {
        switch editor.kind {
        case .newMacro, .newSubCategory:
            ""
        case .renameMacro(let id):
            macroCategories.first { $0.id == id }?.name ?? ""
        case .renameSubCategory(let id):
            subCategories.first { $0.id == id }?.name ?? ""
        }
    }

    private func save(_ editor: CategoryEditor) {
        let name = editorName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = "Il nome non può essere vuoto."
            return
        }

        switch editor.kind {
        case .newMacro:
            guard !macroNameExists(name) else { return duplicateError() }
            modelContext.insert(MacroCategory(name: name, sortOrder: nextMacroSortOrder()))
        case .renameMacro(let id):
            guard let category = macroCategories.first(where: { $0.id == id }) else { return }
            guard !macroNameExists(name, excluding: id) else { return duplicateError() }
            category.name = name
            category.updatedAt = .now
        case .newSubCategory(let macroID):
            guard let macroCategory = macroCategories.first(where: { $0.id == macroID }) else { return }
            guard !subNameExists(name, in: macroID) else { return duplicateError() }
            modelContext.insert(
                SubCategory(
                    name: name,
                    macroCategory: macroCategory,
                    sortOrder: nextSubSortOrder(in: macroID)
                )
            )
        case .renameSubCategory(let id):
            guard let subCategory = subCategories.first(where: { $0.id == id }) else { return }
            let macroID = subCategory.macroCategory.id
            guard !subNameExists(name, in: macroID, excluding: id) else { return duplicateError() }
            subCategory.name = name
            subCategory.updatedAt = .now
        }

        if commitChanges() { self.editor = nil }
    }

    private func archive(_ category: MacroCategory) {
        category.isArchived = true
        category.updatedAt = .now
        commitChanges()
    }

    private func archive(_ category: SubCategory) {
        category.isArchived = true
        category.updatedAt = .now
        commitChanges()
    }

    @discardableResult
    private func commitChanges() -> Bool {
        do {
            try modelContext.save()
            errorMessage = nil
            return true
        } catch {
            modelContext.rollback()
            errorMessage = "Non è stato possibile aggiornare le categorie. Riprova."
            return false
        }
    }

    private func macroNameExists(_ name: String, excluding id: UUID? = nil) -> Bool {
        macroCategories.contains {
            $0.id != id && !$0.isArchived && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }
    }

    private func subNameExists(_ name: String, in macroID: UUID, excluding id: UUID? = nil) -> Bool {
        subCategories.contains {
            $0.id != id
            && !$0.isArchived
            && $0.macroCategory.id == macroID
            && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }
    }

    private func nextMacroSortOrder() -> Int {
        (macroCategories.map(\.sortOrder).max() ?? 0) + 1
    }

    private func nextSubSortOrder(in macroID: UUID) -> Int {
        (subCategories.filter { $0.macroCategory.id == macroID }.map(\.sortOrder).max() ?? 0) + 1
    }

    private func duplicateError() {
        errorMessage = "Esiste già una categoria con questo nome."
    }
}

private struct CategoryEditor: Identifiable {
    enum Kind {
        case newMacro
        case renameMacro(UUID)
        case newSubCategory(UUID)
        case renameSubCategory(UUID)
    }

    let id = UUID()
    let kind: Kind

    var title: String {
        switch kind {
        case .newMacro:
            "Nuova macrocategoria"
        case .renameMacro:
            "Rinomina macrocategoria"
        case .newSubCategory:
            "Nuova sottocategoria"
        case .renameSubCategory:
            "Rinomina sottocategoria"
        }
    }

    static let newMacro = CategoryEditor(kind: .newMacro)
    static func renameMacro(_ id: UUID) -> CategoryEditor {
        CategoryEditor(kind: .renameMacro(id))
    }
    static func newSubCategory(_ macroID: UUID) -> CategoryEditor {
        CategoryEditor(kind: .newSubCategory(macroID))
    }
    static func renameSubCategory(_ id: UUID) -> CategoryEditor {
        CategoryEditor(kind: .renameSubCategory(id))
    }
}
