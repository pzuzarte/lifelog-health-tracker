import SwiftUI
import SwiftData

struct FieldsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackerField.order) private var fields: [TrackerField]
    @Query private var allEntries: [LogEntry]

    @State private var showingAddField = false
    @State private var fieldToEdit: TrackerField?
    @State private var showingExport = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(fields) { field in
                    FieldRow(field: field)
                        .contentShape(Rectangle())
                        .onTapGesture { fieldToEdit = field }
                }
                .onDelete(perform: deleteFields)
                .onMove(perform: moveFields)

                SeedDataView()
            }
            .navigationTitle("Tracking Fields")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { showingExport = true } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button { showingAddField = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddField) {
                AddFieldView()
            }
            .sheet(item: $fieldToEdit) { field in
                AddFieldView(existingField: field)
            }
            .sheet(isPresented: $showingExport) {
                ExportView(entries: allEntries, isPresented: $showingExport)
            }
        }
    }

    private func deleteFields(at offsets: IndexSet) {
        offsets.map { fields[$0] }.forEach { modelContext.delete($0) }
        do { try modelContext.save() } catch { print("❌ Delete error: \(error)") }
    }

    private func moveFields(from source: IndexSet, to destination: Int) {
        var reordered = fields
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, field) in reordered.enumerated() { field.order = index }
        do { try modelContext.save() } catch { print("❌ Move error: \(error)") }
    }
}

struct FieldRow: View {
    let field: TrackerField

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(field.color.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: field.icon)
                    .foregroundColor(field.color)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(field.name).font(.headline)
                Text(field.fieldType.rawValue).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            if !field.isActive {
                Text("Hidden").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
