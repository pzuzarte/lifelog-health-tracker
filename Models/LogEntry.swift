import SwiftData
import Foundation

@Model
class LogEntry {
    var id:        UUID
    var date:      Date
    var fieldID:   UUID
    var fieldName: String
    var value:     String
    var isAllDay:  Bool
    /// Optional end time — set for shift-work entries and toggle entries with duration.
    /// nil means "point in time" (no known duration).
    var endDate:   Date?

    init(date: Date, fieldID: UUID, fieldName: String, value: String,
         isAllDay: Bool = false, endDate: Date? = nil) {
        self.id        = UUID()
        self.date      = date
        self.fieldID   = fieldID
        self.fieldName = fieldName
        self.value     = value
        self.isAllDay  = isAllDay
        self.endDate   = endDate
    }

    var dateOnly: Date {
        Calendar.current.startOfDay(for: date)
    }

    var boolValue: Bool {
        value == "true"
    }

    var doubleValue: Double? {
        Double(value)
    }
}
