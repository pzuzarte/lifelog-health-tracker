import SwiftUI
import SwiftData

struct DayLogSheet: View {
    let date: Date

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Query(sort: \TrackerField.order) private var fields: [TrackerField]
    @Query private var allEntries: [LogEntry]

    private var activeFields: [TrackerField] {
        fields.filter { $0.isActive }
    }

    private var dayEntries: [LogEntry] {
        let start = Calendar.current.startOfDay(for: date)
        let end   = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        return allEntries.filter { $0.date >= start && $0.date < end }
    }

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d, yyyy"
        return f
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if activeFields.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 48))
                                .foregroundColor(.secondary)
                            Text("No tracking fields yet.")
                                .font(.headline)
                            Text("Go to the Fields tab to add things you'd like to track.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 60)
                    } else {
                        ForEach(activeFields) { field in
                            FieldLogCard(
                                field: field,
                                entries: dayEntries,
                                logDate: date,
                                onSave: { value, entryDate, isAllDay, endDate in
                                    saveEntry(for: field, value: value, date: entryDate,
                                              isAllDay: isAllDay, endDate: endDate)
                                },
                                onDelete: { deleteEntry(for: field) }
                            )
                        }
                    }
                }
                .padding()
            }
            .navigationTitle(dateFormatter.string(from: date))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func saveEntry(for field: TrackerField, value: String, date: Date,
                           isAllDay: Bool, endDate: Date? = nil) {
        deleteEntry(for: field)
        let entry = LogEntry(date: date, fieldID: field.id, fieldName: field.name,
                             value: value, isAllDay: isAllDay, endDate: endDate)
        modelContext.insert(entry)
        do { try modelContext.save() } catch { print("❌ Save error: \(error)") }
    }

    private func deleteEntry(for field: TrackerField) {
        dayEntries
            .filter { $0.fieldID == field.id }
            .forEach { modelContext.delete($0) }
        do { try modelContext.save() } catch { print("❌ Delete error: \(error)") }
    }
}
