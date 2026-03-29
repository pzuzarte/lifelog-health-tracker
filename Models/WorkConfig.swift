import Foundation
import SwiftUI

// MARK: - Schedule type

enum WorkScheduleType: String, Codable {
    case shiftWork   = "shiftWork"
    case setSchedule = "setSchedule"
}

// MARK: - Shift definition (for shift work)

struct ShiftDefinition: Codable, Identifiable {
    var id:         UUID   = UUID()
    var name:       String           // "Day Shift", "Night Shift"
    var startHour:  Int              // 0–23
    var startMin:   Int    = 0
    var endHour:    Int
    var endMin:     Int    = 0
    var colorName:  String = "blue"

    var timeRange: String {
        String(format: "%02d:%02d – %02d:%02d", startHour, startMin, endHour, endMin)
    }

    var color: Color {
        switch colorName {
        case "red":    return .red
        case "orange": return .orange
        case "green":  return .green
        case "purple": return .purple
        case "pink":   return .pink
        case "teal":   return .teal
        default:       return .blue
        }
    }
}

// MARK: - Work config

struct WorkConfig: Codable {
    // Shared
    var scheduleType:  WorkScheduleType = .setSchedule

    // Shift-work
    var shifts: [ShiftDefinition] = [
        ShiftDefinition(name: "Day Shift",   startHour: 7,  endHour: 15, colorName: "blue"),
        ShiftDefinition(name: "Night Shift", startHour: 23, endHour: 7,  colorName: "purple")
    ]

    // Set-schedule
    var workDays:     [Int] = [2, 3, 4, 5, 6]   // Calendar weekdays: 1=Sun 2=Mon … 7=Sat
    var startHour:    Int   = 9
    var startMin:     Int   = 0
    var endHour:      Int   = 17
    var endMin:       Int   = 0
    var autoPopulate: Bool  = false

    var setScheduleTimeRange: String {
        String(format: "%02d:%02d – %02d:%02d", startHour, startMin, endHour, endMin)
    }

    // Is `date` a scheduled work day?
    func isWorkDay(_ date: Date) -> Bool {
        guard scheduleType == .setSchedule else { return false }
        let weekday = Calendar.current.component(.weekday, from: date)
        return workDays.contains(weekday)
    }

    // MARK: Serialisation
    func toJSON() -> String {
        let data = (try? JSONEncoder().encode(self)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    static func from(_ json: String) -> WorkConfig {
        guard
            let data   = json.data(using: .utf8),
            let config = try? JSONDecoder().decode(WorkConfig.self, from: data)
        else { return WorkConfig() }
        return config
    }
}

// MARK: - Day-name helpers

extension WorkConfig {
    static let weekdayNames: [(Int, String)] = [
        (2, "Mon"), (3, "Tue"), (4, "Wed"),
        (5, "Thu"), (6, "Fri"), (7, "Sat"), (1, "Sun")
    ]
}
