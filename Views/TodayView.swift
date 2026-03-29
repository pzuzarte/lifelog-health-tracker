import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackerField.order) private var fields: [TrackerField]
    @Query private var allEntries: [LogEntry]

    private var activeFields: [TrackerField] {
        fields.filter { $0.isActive }
    }

    private var todayEntries: [LogEntry] {
        let today    = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
        return allEntries.filter { $0.date >= today && $0.date < tomorrow }
    }

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d"
        return f
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if activeFields.isEmpty {
                        emptyState
                    } else {
                        ForEach(activeFields) { field in
                            FieldLogCard(
                                field: field,
                                entries: todayEntries,
                                logDate: Date(),
                                onSave: { value, date, isAllDay, endDate in
                                    saveEntry(for: field, value: value, date: date,
                                              isAllDay: isAllDay, endDate: endDate)
                                },
                                onDelete: { deleteEntry(for: field) }
                            )
                        }
                    }
                }
                .padding()
            }
            .navigationTitle(dateFormatter.string(from: Date()))
            .navigationBarTitleDisplayMode(.large)
            .onAppear { autoPopulateWorkFields() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "plus.circle")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("No tracking fields yet")
                .font(.headline)
            Text("Go to the Fields tab to add things you'd like to track.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 80)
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
        let today    = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
        allEntries
            .filter { $0.fieldID == field.id && $0.date >= today && $0.date < tomorrow }
            .forEach { modelContext.delete($0) }
        do { try modelContext.save() } catch { print("❌ Delete error: \(error)") }
    }

    /// Creates entries for set-schedule work fields if today is a scheduled day
    /// and no entry exists yet. Runs silently on every app launch.
    private func autoPopulateWorkFields() {
        let today    = Date()
        let cal      = Calendar.current
        let dayStart = cal.startOfDay(for: today)
        let dayEnd   = cal.date(byAdding: .day, value: 1, to: dayStart)!

        for field in fields where field.fieldType == .work {
            let config = field.workConfig
            guard config.scheduleType == .setSchedule,
                  config.autoPopulate,
                  config.isWorkDay(today) else { continue }

            let alreadyExists = allEntries.contains {
                $0.fieldID == field.id && $0.date >= dayStart && $0.date < dayEnd
            }
            guard !alreadyExists else { continue }

            let entry = LogEntry(
                date:      dayStart,
                fieldID:   field.id,
                fieldName: field.name,
                value:     config.setScheduleTimeRange,
                isAllDay:  false
            )
            modelContext.insert(entry)
        }
        do { try modelContext.save() } catch { print("❌ Auto-populate error: \(error)") }
    }
}
