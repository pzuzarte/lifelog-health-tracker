import SwiftUI

// MARK: - Sheet mode  (now internal so AddFieldView can host the sheet)

enum ShiftSheetMode: Identifiable {
    case add
    case edit(ShiftDefinition)

    var id: String {
        switch self {
        case .add:             return "add"
        case .edit(let s):     return s.id.uuidString
        }
    }

    var shift: ShiftDefinition? {
        if case .edit(let s) = self { return s }
        return nil
    }
}

// MARK: - Reliable time-from-components helper

func makeTime(hour: Int, minute: Int) -> Date {
    let now = Date()
    return Calendar.current.date(
        bySettingHour: hour, minute: minute, second: 0, of: now
    ) ?? now
}

// MARK: - Top-level editor (embedded in AddFieldView)
// onShiftSheet is called when the user wants to add/edit a shift.
// AddFieldView owns the actual sheet presentation so it is never
// dismissed by a Form cell recycling underneath it.

struct WorkConfigEditor: View {
    @Binding var config: WorkConfig
    let onShiftSheet: (ShiftSheetMode) -> Void

    var body: some View {
        Section("Work Schedule Type") {
            Picker("Type", selection: $config.scheduleType) {
                Text("Shift Work").tag(WorkScheduleType.shiftWork)
                Text("Set Schedule").tag(WorkScheduleType.setSchedule)
            }
            .pickerStyle(.segmented)
            .padding(.vertical, 4)
        }

        if config.scheduleType == .shiftWork {
            ShiftWorkEditor(config: $config, onShiftSheet: onShiftSheet)
        } else {
            SetScheduleEditor(config: $config)
        }
    }
}

// MARK: - Shift work editor  (no sheet here — parent owns it)

struct ShiftWorkEditor: View {
    @Binding var config: WorkConfig
    let onShiftSheet: (ShiftSheetMode) -> Void

    var body: some View {
        Section {
            ForEach(config.shifts) { shift in
                HStack {
                    Circle()
                        .fill(shift.color)
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(shift.name).font(.subheadline)
                        Text(shift.timeRange)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Edit") { onShiftSheet(.edit(shift)) }
                        .font(.caption)
                        .buttonStyle(.borderless)
                }
            }
            .onDelete { config.shifts.remove(atOffsets: $0) }

            Button { onShiftSheet(.add) } label: {
                Label("Add Shift", systemImage: "plus.circle")
            }
        } header: {
            Text("Shifts")
        } footer: {
            Text("Users pick from these shifts when logging.")
                .font(.caption)
        }
    }
}

// MARK: - Set schedule editor

struct SetScheduleEditor: View {
    @Binding var config: WorkConfig

    @State private var startTime: Date = makeTime(hour: 9,  minute: 0)
    @State private var endTime:   Date = makeTime(hour: 17, minute: 0)
    @State private var didLoad    = false

    var body: some View {
        Section("Work Days") {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible()), count: 7),
                spacing: 8
            ) {
                ForEach(WorkConfig.weekdayNames, id: \.0) { item in
                    let num      = item.0
                    let label    = item.1
                    let selected = config.workDays.contains(num)
                    Text(label)
                        .font(.caption2)
                        .fontWeight(selected ? .bold : .regular)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(selected ? Color.blue : Color(.systemGray5))
                        .foregroundColor(selected ? .white : .primary)
                        .cornerRadius(6)
                        .onTapGesture {
                            if selected {
                                config.workDays.removeAll { $0 == num }
                            } else {
                                config.workDays.append(num)
                            }
                        }
                }
            }
            .padding(.vertical, 4)
        }

        Section("Hours") {
            DatePicker("Start", selection: $startTime, displayedComponents: .hourAndMinute)
                .onChange(of: startTime) { _, t in
                    config.startHour = Calendar.current.component(.hour,   from: t)
                    config.startMin  = Calendar.current.component(.minute, from: t)
                }
            DatePicker("End", selection: $endTime, displayedComponents: .hourAndMinute)
                .onChange(of: endTime) { _, t in
                    config.endHour = Calendar.current.component(.hour,   from: t)
                    config.endMin  = Calendar.current.component(.minute, from: t)
                }
        }
        .onAppear {
            guard !didLoad else { return }
            didLoad   = true
            startTime = makeTime(hour: config.startHour, minute: config.startMin)
            endTime   = makeTime(hour: config.endHour,   minute: config.endMin)
        }

        Section {
            Toggle(isOn: $config.autoPopulate) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Auto-populate each work day")
                    Text("Entry is created automatically — delete it on days off")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

// MARK: - Shift editor sheet  (presented by AddFieldView, not by ShiftWorkEditor)

struct ShiftEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    let shift:  ShiftDefinition?
    let onSave: (ShiftDefinition) -> Void

    @State private var name:      String = ""
    @State private var startTime: Date   = makeTime(hour: 9,  minute: 0)
    @State private var endTime:   Date   = makeTime(hour: 17, minute: 0)
    @State private var colorName: String = "blue"
    @State private var didLoad           = false

    private let palette: [(String, Color)] = [
        ("blue", .blue), ("purple", .purple), ("green", .green),
        ("orange", .orange), ("red", .red), ("pink", .pink), ("teal", .teal)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Shift Name") {
                    TextField("e.g. Day Shift, Night Shift", text: $name)
                }

                Section("Hours") {
                    DatePicker(
                        "Start",
                        selection: $startTime,
                        displayedComponents: .hourAndMinute
                    )
                    DatePicker(
                        "End",
                        selection: $endTime,
                        displayedComponents: .hourAndMinute
                    )
                }

                Section("Colour") {
                    HStack(spacing: 14) {
                        ForEach(palette, id: \.0) { item in
                            let pName  = item.0
                            let pColor = item.1
                            Circle()
                                .fill(pColor)
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle().stroke(
                                        Color.primary.opacity(0.5),
                                        lineWidth: colorName == pName ? 3 : 0
                                    )
                                )
                                .scaleEffect(colorName == pName ? 1.15 : 1.0)
                                .animation(.spring(duration: 0.2), value: colorName)
                                .onTapGesture { colorName = pName }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(shift == nil ? "New Shift" : "Edit Shift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") { saveAndDismiss() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                        .fontWeight(.semibold)
                }
            }
            .onAppear { loadExisting() }
        }
    }

    private func loadExisting() {
        guard !didLoad else { return }
        didLoad = true
        guard let s = shift else { return }
        name      = s.name
        colorName = s.colorName
        startTime = makeTime(hour: s.startHour, minute: s.startMin)
        endTime   = makeTime(hour: s.endHour,   minute: s.endMin)
    }

    private func saveAndDismiss() {
        let cal = Calendar.current
        let saved = ShiftDefinition(
            id:        shift?.id ?? UUID(),
            name:      name.trimmingCharacters(in: .whitespaces),
            startHour: cal.component(.hour,   from: startTime),
            startMin:  cal.component(.minute, from: startTime),
            endHour:   cal.component(.hour,   from: endTime),
            endMin:    cal.component(.minute, from: endTime),
            colorName: colorName
        )
        onSave(saved)
        dismiss()
    }
}
