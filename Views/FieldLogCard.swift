import SwiftUI

struct FieldLogCard: View {
    let field:    TrackerField
    let entries:  [LogEntry]
    let logDate:  Date
    // endDate is nil for point-in-time events, non-nil when duration is known
    let onSave:   (String, Date, Bool, Date?) -> Void
    let onDelete: () -> Void

    @State private var toggleValue:      Bool   = false
    @State private var scaleValue:       Double = 5
    @State private var numberValue:      String = ""
    @State private var textValue:        String = ""
    @State private var isAllDay:         Bool   = false
    @State private var entryTime:        Date   = Date()
    @State private var selectedShift:    String = ""
    @State private var hasDuration:      Bool   = false
    @State private var durationEndTime:  Date   = Date()

    private var currentEntry: LogEntry? {
        entries.first { $0.fieldID == field.id }
    }

    private var isShiftWork: Bool {
        field.fieldType == .work && field.workConfig.scheduleType == .shiftWork
    }

    private var effectiveDate: Date {
        if isAllDay { return Calendar.current.startOfDay(for: logDate) }
        let timeParts = Calendar.current.dateComponents([.hour, .minute], from: entryTime)
        var dateParts = Calendar.current.dateComponents([.year, .month, .day], from: logDate)
        dateParts.hour   = timeParts.hour
        dateParts.minute = timeParts.minute
        return Calendar.current.date(from: dateParts) ?? logDate
    }

    /// End date for toggle fields that have a duration enabled
    private var computedEndDate: Date? {
        guard hasDuration && !isAllDay else { return nil }
        let timeParts = Calendar.current.dateComponents([.hour, .minute], from: durationEndTime)
        var dateParts = Calendar.current.dateComponents([.year, .month, .day], from: logDate)
        dateParts.hour   = timeParts.hour
        dateParts.minute = timeParts.minute
        return Calendar.current.date(from: dateParts)
    }

    /// Start date of a shift on logDate
    private func shiftStartDate(_ shift: ShiftDefinition) -> Date {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: logDate)
        parts.hour   = shift.startHour
        parts.minute = shift.startMin
        return Calendar.current.date(from: parts) ?? logDate
    }

    /// End date of a shift — may be on the NEXT calendar day for overnight shifts
    private func shiftEndDate(_ shift: ShiftDefinition) -> Date {
        let isOvernight = shift.endHour < shift.startHour ||
                          (shift.endHour == shift.startHour && shift.endMin < shift.startMin)
        let baseDay = isOvernight
            ? (Calendar.current.date(byAdding: .day, value: 1, to: logDate) ?? logDate)
            : logDate
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: baseDay)
        parts.hour   = shift.endHour
        parts.minute = shift.endMin
        return Calendar.current.date(from: parts) ?? logDate
    }

    /// Human-readable span label, noting "+1 day" for overnight shifts
    private func shiftSpanLabel(_ shift: ShiftDefinition) -> String {
        let overnight = shift.endHour < shift.startHour ||
                        (shift.endHour == shift.startHour && shift.endMin < shift.startMin)
        return overnight ? "\(shift.timeRange) (+1 day)" : shift.timeRange
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {

            // Header
            HStack {
                Image(systemName: field.icon)
                    .foregroundColor(field.color)
                    .font(.title3)
                Text(field.name)
                    .font(.headline)
                Spacer()
                if let entry = currentEntry {
                    VStack(alignment: .trailing, spacing: 2) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        if isShiftWork {
                            Text(entry.value)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        } else {
                            Text(entry.isAllDay
                                 ? "All day"
                                 : entry.date.formatted(date: .omitted, time: .shortened))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

            // Time options — hidden for shift work (shift defines the time)
            if !isShiftWork {
                HStack {
                    Toggle("All day", isOn: $isAllDay)
                        .font(.subheadline)
                        .tint(field.color)
                    if !isAllDay {
                        Spacer()
                        DatePicker("", selection: $entryTime,
                                   displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                }
            }

            // Input
            switch field.fieldType {
            case .toggle: toggleInput
            case .scale:  scaleInput
            case .number: numberInput
            case .text:   textInput
            case .work:   workInput
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.07), radius: 4, x: 0, y: 2)
        .onAppear { loadCurrentValue() }
        .onChange(of: entries) { _, _ in loadValueState() }
    }

    // MARK: - Toggle input (with optional duration)

    private var toggleInput: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Occurred", isOn: $toggleValue)
                .onChange(of: toggleValue) { _, newValue in
                    if newValue { onSave("true", effectiveDate, isAllDay, computedEndDate) }
                    else { onDelete() }
                }

            // Duration picker — only when event occurred and has a specific time
            if toggleValue && !isAllDay {
                Divider()
                HStack {
                    Toggle("Add duration", isOn: $hasDuration)
                        .font(.subheadline)
                        .tint(field.color)
                        .onChange(of: hasDuration) { _, _ in
                            if toggleValue {
                                onSave("true", effectiveDate, isAllDay, computedEndDate)
                            }
                        }
                    if hasDuration {
                        Spacer()
                        DatePicker("Ends", selection: $durationEndTime,
                                   displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .onChange(of: durationEndTime) { _, _ in
                                if toggleValue && hasDuration {
                                    onSave("true", effectiveDate, isAllDay, computedEndDate)
                                }
                            }
                    }
                }
            }
        }
    }

    private var scaleInput: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Level: \(Int(scaleValue))")
                .foregroundColor(.secondary)
            Slider(value: $scaleValue, in: 1...10, step: 1) { editing in
                if !editing { onSave(String(Int(scaleValue)), effectiveDate, isAllDay, nil) }
            }
            .tint(field.color)
        }
    }

    private var numberInput: some View {
        HStack {
            TextField("Enter value", text: $numberValue)
                .keyboardType(.decimalPad)
                .textFieldStyle(.roundedBorder)
            Button("Save") {
                guard !numberValue.isEmpty else { return }
                onSave(numberValue, effectiveDate, isAllDay, nil)
            }
            .buttonStyle(.borderedProminent)
            .tint(field.color)
        }
    }

    private var textInput: some View {
        VStack(alignment: .trailing, spacing: 8) {
            TextField("Add note…", text: $textValue, axis: .vertical)
                .lineLimit(3...6)
                .textFieldStyle(.roundedBorder)
            Button("Save") {
                guard !textValue.isEmpty else { return }
                onSave(textValue, effectiveDate, isAllDay, nil)
            }
            .buttonStyle(.borderedProminent)
            .tint(field.color)
        }
    }

    // MARK: - Work input

    private var workInput: some View {
        let config = field.workConfig
        return Group {
            if config.scheduleType == .shiftWork {
                shiftPicker(config: config)
            } else {
                setScheduleInput(config: config)
            }
        }
    }

    private func shiftPicker(config: WorkConfig) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Which shift?").font(.subheadline).foregroundColor(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        selectedShift = "Off"
                        onDelete()
                    } label: {
                        Text("Off")
                            .font(.subheadline)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(selectedShift == "Off" || currentEntry == nil
                                        ? Color(.systemGray4) : Color(.systemGray6))
                            .cornerRadius(20)
                    }
                    .buttonStyle(.plain)

                    ForEach(config.shifts) { shift in
                        Button {
                            selectedShift = shift.name
                            // Use shift's own start + end times (handles overnight automatically)
                            onSave(shift.name,
                                   shiftStartDate(shift),
                                   false,
                                   shiftEndDate(shift))
                        } label: {
                            HStack(spacing: 4) {
                                Circle().fill(shift.color).frame(width: 8, height: 8)
                                Text(shift.name).font(.subheadline)
                                Text(shiftSpanLabel(shift))
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(selectedShift == shift.name ? shift.color : Color(.systemGray5))
                            .foregroundColor(selectedShift == shift.name ? .white : .primary)
                            .cornerRadius(20)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func setScheduleInput(config: WorkConfig) -> some View {
        HStack {
            if let entry = currentEntry {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.value).font(.subheadline).foregroundColor(.secondary)
                    Text("Tap × to mark as off").font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Button { onDelete() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red.opacity(0.7))
                        .font(.title3)
                }
                .buttonStyle(.plain)
            } else {
                Text(config.setScheduleTimeRange)
                    .font(.subheadline).foregroundColor(.secondary)
                Spacer()
                Button("Mark Worked") {
                    // Build proper start + end dates for set-schedule entries
                    var sp = Calendar.current.dateComponents([.year, .month, .day], from: logDate)
                    sp.hour = config.startHour; sp.minute = config.startMin
                    let startDate = Calendar.current.date(from: sp) ?? logDate

                    var ep = Calendar.current.dateComponents([.year, .month, .day], from: logDate)
                    ep.hour = config.endHour; ep.minute = config.endMin
                    let endDate = Calendar.current.date(from: ep) ?? logDate

                    onSave(config.setScheduleTimeRange, startDate, false, endDate)
                }
                .buttonStyle(.borderedProminent)
                .tint(field.color)
            }
        }
    }

    // MARK: - State management

    private func loadCurrentValue() {
        let entry = currentEntry
        entryTime = entry.map { $0.isAllDay ? logDate : $0.date } ?? logDate
        isAllDay  = entry?.isAllDay ?? false

        // Restore duration state
        if let end = entry?.endDate {
            hasDuration     = true
            durationEndTime = end
        } else {
            hasDuration     = false
            durationEndTime = Calendar.current.date(
                byAdding: .hour, value: 1, to: entryTime) ?? entryTime
        }

        loadValueState()
    }

    private func loadValueState() {
        guard let entry = currentEntry else { return }
        switch field.fieldType {
        case .toggle: toggleValue   = entry.boolValue
        case .scale:  scaleValue    = entry.doubleValue ?? 5
        case .number: numberValue   = entry.value
        case .text:   textValue     = entry.value
        case .work:   selectedShift = entry.value
        }
    }
}
