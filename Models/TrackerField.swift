import SwiftData
import SwiftUI
import Foundation

enum FieldType: String, Codable, CaseIterable {
    case toggle  = "Yes / No"
    case scale   = "Scale 1–10"
    case number  = "Number"
    case text    = "Notes"
    case work    = "Work"

    var icon: String {
        switch self {
        case .toggle: return "checkmark.circle"
        case .scale:  return "slider.horizontal.3"
        case .number: return "number"
        case .text:   return "text.alignleft"
        case .work:   return "briefcase.fill"
        }
    }
}

@Model
class TrackerField {
    var id:             UUID
    var name:           String
    var icon:           String
    var colorName:      String
    var fieldType:      FieldType
    var order:          Int
    var isActive:       Bool
    var createdAt:      Date
    var connectPoints:  Bool
    /// JSON-encoded WorkConfig — only used when fieldType == .work
    var workConfigData: String?

    init(
        name:           String,
        icon:           String    = "circle.fill",
        colorName:      String    = "blue",
        fieldType:      FieldType = .toggle,
        order:          Int       = 0,
        connectPoints:  Bool?     = nil,
        workConfigData: String?   = nil
    ) {
        self.id             = UUID()
        self.name           = name
        self.icon           = icon
        self.colorName      = colorName
        self.fieldType      = fieldType
        self.order          = order
        self.isActive       = true
        self.createdAt      = Date()
        self.connectPoints  = connectPoints ?? (fieldType == .scale || fieldType == .number)
        self.workConfigData = workConfigData
    }

    // Convenience accessor
    var workConfig: WorkConfig {
        get { workConfigData.map(WorkConfig.from) ?? WorkConfig() }
        set { workConfigData = newValue.toJSON() }
    }

    var color: Color {
        switch colorName {
        case "red":    return .red
        case "orange": return .orange
        case "yellow": return .yellow
        case "green":  return .green
        case "blue":   return .blue
        case "purple": return .purple
        case "pink":   return .pink
        case "teal":   return .teal
        default:       return .blue
        }
    }
}
