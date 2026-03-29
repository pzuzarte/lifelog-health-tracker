import SwiftUI
import SwiftData
import Charts

// MARK: - Gantt bar data model

private struct GanttBar: Identifiable {
    let id       = UUID()
    let xStart:    Date
    let xEnd:      Date
    let yStart:    Double   // hour of day, 0–24
    let yEnd:      Double
    let color:     Color
    let shiftName: String
}

struct TrendsView: View {
    @Query(sort: \TrackerField.order) private var fields: [TrackerField]
    @Query private var allEntries: [LogEntry]

    @State private var selectedFields: Set<UUID> = []
    @State private var timeRange: TimeRange = .month

    enum TimeRange: String, CaseIterable {
        case week        = "1W"
        case month       = "1M"
        case threeMonths = "3M"
        case sixMonths   = "6M"
        case oneYear     = "1Y"
        case twoYears    = "2Y"

        var days: Int {
            switch self {
            case .week:        return 7
            case .month:       return 30
            case .threeMonths: return 90
            case .sixMonths:   return 180
            case .oneYear:     return 365
            case .twoYears:    return 730
            }
        }
    }

    private var activeFields: [TrackerField] { fields.filter { $0.isActive } }

    private var chosenFields: [TrackerField] {
        activeFields.filter { selectedFields.contains($0.id) }
    }

    private var rangeStart: Date {
        Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date())!
    }

    private func entries(for field: TrackerField) -> [LogEntry] {
        allEntries
            .filter { $0.fieldID == field.id && $0.date >= rangeStart }
            .sorted { $0.date < $1.date }
    }

    private var workFields:    [TrackerField] { chosenFields.filter { $0.fieldType == .work } }
    private var regularFields: [TrackerField] { chosenFields.filter { $0.fieldType != .work && $0.fieldType != .text } }
    private var textFields:    [TrackerField] { chosenFields.filter { $0.fieldType == .text } }

    private var isTextOnly: Bool {
        !chosenFields.isEmpty && chosenFields.allSatisfy { $0.fieldType == .text }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if activeFields.isEmpty {
                    emptyState
                } else {
                    fieldPicker.padding(.top, 8)
                    timeRangePicker.padding(.vertical, 8)

                    if chosenFields.isEmpty {
                        selectPrompt
                    } else if isTextOnly {
                        textList
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 20) {
                                if !workFields.isEmpty {
                                    workGanttSection
                                }
                                if !regularFields.isEmpty {
                                    regularChartSection
                                }
                                if !textFields.isEmpty {
                                    textSectionInline
                                }
                            }
                            .padding(.bottom, 20)
                        }
                    }
                }
            }
            .navigationTitle("Trends")
            .onAppear {
                if selectedFields.isEmpty, let first = activeFields.first {
                    selectedFields.insert(first.id)
                }
            }
        }
    }

    // MARK: - Field picker

    private var fieldPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(activeFields) { field in
                    let isSelected = selectedFields.contains(field.id)
                    Button {
                        if isSelected { selectedFields.remove(field.id) }
                        else          { selectedFields.insert(field.id) }
                    } label: {
                        HStack(spacing: 5) {
                            if isSelected {
                                Image(systemName: "checkmark").font(.caption2).fontWeight(.bold)
                            }
                            Image(systemName: field.icon).font(.caption)
                            Text(field.name).font(.subheadline)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(isSelected ? field.color : Color(.systemGray5))
                        .foregroundColor(isSelected ? .white : .primary)
                        .cornerRadius(20)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
    }

    // MARK: - Time range picker

    private var timeRangePicker: some View {
        HStack(spacing: 0) {
            ForEach(TimeRange.allCases, id: \.self) { range in
                Button {
                    timeRange = range
                } label: {
                    Text(range.rawValue)
                        .font(.subheadline)
                        .fontWeight(timeRange == range ? .semibold : .regular)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(timeRange == range ? Color.blue : Color(.systemGray6))
                        .foregroundColor(timeRange == range ? .white : .primary)
                }
                .buttonStyle(.plain)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal)
    }

    // MARK: - Work Gantt chart

    private var workGanttSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Work Schedule")
                .font(.headline)
                .padding(.horizontal)

            // Shift legend
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(workFields) { field in
                        let config = field.workConfig
                        if config.scheduleType == .shiftWork {
                            ForEach(config.shifts) { shift in
                                HStack(spacing: 4) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(shift.color)
                                        .frame(width: 14, height: 10)
                                    Text(shift.name).font(.caption).foregroundColor(.secondary)
                                    Text(shift.timeRange).font(.caption2).foregroundColor(.secondary)
                                }
                            }
                        } else {
                            HStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(field.color)
                                    .frame(width: 14, height: 10)
                                Text(field.name).font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(.horizontal)
            }

            let bars = gantBars(for: workFields)

            if bars.isEmpty {
                Text("No work entries in this period")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
            } else {
                Chart(bars) { bar in
                    RectangleMark(
                        xStart: .value("Day", bar.xStart),
                        xEnd:   .value("Day", bar.xEnd),
                        yStart: .value("Hour", bar.yStart),
                        yEnd:   .value("Hour", bar.yEnd)
                    )
                    .foregroundStyle(bar.color.opacity(0.85))
                    .cornerRadius(3)
                }
                .chartXScale(domain: rangeStart...Date())
                .chartYScale(domain: 0.0...24.0)
                .chartYAxis {
                    AxisMarks(values: [0, 6, 12, 18, 24]) { val in
                        AxisGridLine()
                        AxisValueLabel {
                            if let h = val.as(Double.self) {
                                Text(hourLabel(h)).font(.caption2)
                            }
                        }
                    }
                }
                .frame(height: 220)
                .padding(.horizontal)
            }

            entryCounts(for: workFields)
        }
        .padding(.top, 8)
    }

    // MARK: - Regular value chart (toggle / scale / number)

    private var regularChartSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Legend
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(regularFields) { field in
                        HStack(spacing: 4) {
                            Circle().fill(field.color).frame(width: 8, height: 8)
                            Text(field.name).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal)
            }

            Chart {
                ForEach(regularFields) { field in
                    let fieldEntries = entries(for: field)

                    if field.fieldType == .toggle {
                        ForEach(fieldEntries.filter { $0.value == "true" }) { entry in
                            PointMark(
                                x: .value("Date", entry.date),
                                y: .value(field.name, 1.0)
                            )
                            .foregroundStyle(field.color)
                            .symbolSize(timeRange.days > 90 ? 20 : 40)
                        }
                    } else if field.connectPoints {
                        ForEach(
                            fieldEntries.compactMap { e -> (Date, Double)? in
                                guard let v = Double(e.value) else { return nil }
                                return (e.date, v)
                            },
                            id: \.0
                        ) { (date, value) in
                            LineMark(
                                x: .value("Date", date),
                                y: .value("Value", value),
                                series: .value("Field", field.name)
                            )
                            .foregroundStyle(field.color)
                            .interpolationMethod(.catmullRom)

                            PointMark(
                                x: .value("Date", date),
                                y: .value("Value", value)
                            )
                            .foregroundStyle(field.color)
                            .symbolSize(timeRange.days > 90 ? 15 : 40)
                        }
                    } else {
                        ForEach(
                            fieldEntries.compactMap { e -> (Date, Double)? in
                                guard let v = Double(e.value) else { return nil }
                                return (e.date, v)
                            },
                            id: \.0
                        ) { (date, value) in
                            PointMark(
                                x: .value("Date", date),
                                y: .value("Value", value)
                            )
                            .foregroundStyle(field.color)
                            .symbolSize(timeRange.days > 90 ? 25 : 50)
                        }
                    }
                }
            }
            .chartXScale(domain: rangeStart...Date())
            .frame(height: 220)
            .padding(.horizontal)

            entryCounts(for: regularFields)
        }
        .padding(.top, 8)
    }

    // MARK: - Text list (inline, when mixed with other types)

    private var textSectionInline: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(textFields) { field in
                Text(field.name).font(.headline).padding(.horizontal).padding(.top, 4)
                ForEach(entries(for: field).reversed()) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.date, style: .date).font(.caption).foregroundColor(.secondary)
                        Text(entry.value).font(.subheadline)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
                    .padding(.horizontal)
                }
            }
        }
    }

    // MARK: - Helpers

    private func entryCounts(for someFields: [TrackerField]) -> some View {
        HStack(spacing: 16) {
            ForEach(someFields) { field in
                HStack(spacing: 4) {
                    Circle().fill(field.color).frame(width: 6, height: 6)
                    Text("\(entries(for: field).count) entries")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal)
    }

    /// Converts a 0–24 Double hour value to a human-readable label
    private func hourLabel(_ hour: Double) -> String {
        let h = Int(hour) % 24
        switch h {
        case 0:  return "12 AM"
        case 12: return "12 PM"
        default: return h < 12 ? "\(h) AM" : "\(h - 12) PM"
        }
    }

    /// Builds the flat list of GanttBar values for all work fields
    private func gantBars(for workFields: [TrackerField]) -> [GanttBar] {
        var bars: [GanttBar] = []
        let cal = Calendar.current
        // Bar padding: each bar fills ~84% of the day width (8% each side)
        let leadSec: TimeInterval = 2 * 3600
        let trailSec: TimeInterval = 22 * 3600

        for field in workFields {
            let config = field.workConfig
            let fieldEntries = entries(for: field)

            for entry in fieldEntries {
                let dayStart = cal.startOfDay(for: entry.date)
                let xS = dayStart.addingTimeInterval(leadSec)
                let xE = dayStart.addingTimeInterval(trailSec)

                if config.scheduleType == .shiftWork {
                    guard let shift = config.shifts.first(where: { $0.name == entry.value })
                    else { continue }

                    let startH = Double(shift.startHour) + Double(shift.startMin) / 60
                    let endH   = Double(shift.endHour)   + Double(shift.endMin)   / 60
                    let isOvernight = endH < startH

                    if isOvernight {
                        // Evening portion (startH → midnight)
                        bars.append(GanttBar(
                            xStart: xS, xEnd: xE,
                            yStart: startH, yEnd: 24.0,
                            color: shift.color, shiftName: shift.name
                        ))
                        // Morning continuation on the next day (midnight → endH)
                        let nextDay = cal.date(byAdding: .day, value: 1, to: dayStart)!
                        bars.append(GanttBar(
                            xStart: nextDay.addingTimeInterval(leadSec),
                            xEnd:   nextDay.addingTimeInterval(trailSec),
                            yStart: 0.0, yEnd: endH,
                            color: shift.color, shiftName: shift.name + " (cont.)"
                        ))
                    } else {
                        bars.append(GanttBar(
                            xStart: xS, xEnd: xE,
                            yStart: startH, yEnd: endH,
                            color: shift.color, shiftName: shift.name
                        ))
                    }
                } else {
                    // Set schedule
                    let startH = Double(config.startHour) + Double(config.startMin) / 60
                    let endH   = Double(config.endHour)   + Double(config.endMin)   / 60
                    bars.append(GanttBar(
                        xStart: xS, xEnd: xE,
                        yStart: startH, yEnd: endH,
                        color: field.color, shiftName: config.setScheduleTimeRange
                    ))
                }
            }
        }
        return bars
    }

    // MARK: - Text-only full-screen list

    private var textList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(chosenFields) { field in
                    Text(field.name).font(.headline).padding(.horizontal).padding(.top, 4)
                    ForEach(entries(for: field).reversed()) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.date, style: .date).font(.caption).foregroundColor(.secondary)
                            Text(entry.value).font(.subheadline)
                        }
                        .padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.systemGray6)).cornerRadius(8)
                        .padding(.horizontal)
                    }
                }
            }
            .padding(.bottom)
        }
    }

    // MARK: - Empty states

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 48)).foregroundColor(.secondary)
            Text("No tracking fields yet").font(.headline)
            Text("Add fields in the Fields tab to start tracking.")
                .font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .padding(.top, 80).padding(.horizontal)
    }

    private var selectPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "hand.tap").font(.system(size: 36)).foregroundColor(.secondary)
            Text("Tap fields above to display them")
                .font(.subheadline).foregroundColor(.secondary)
        }
        .padding(.top, 40)
    }
}
