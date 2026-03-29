import SwiftUI
import SwiftData

struct AddFieldView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TrackerField.order) private var fields: [TrackerField]

    var existingField: TrackerField? = nil

    @State private var name:           String     = ""
    @State private var icon:           String     = "circle.fill"
    @State private var colorName:      String     = "blue"
    @State private var fieldType:      FieldType  = .toggle
    @State private var isActive:       Bool       = true
    @State private var connectPoints:  Bool       = false
    @State private var workConfig:     WorkConfig = WorkConfig()
    @State private var shiftSheetMode: ShiftSheetMode? = nil   // ← sheet lives HERE

    private var isEditing: Bool { existingField != nil }

    let palette: [(String, Color)] = [
        ("red", .red), ("orange", .orange), ("yellow", .yellow), ("green", .green),
        ("blue", .blue), ("purple", .purple), ("pink", .pink), ("teal", .teal)
    ]

    let icons = [
        "heart.fill", "brain.head.profile", "figure.walk", "fork.knife",
        "moon.fill", "drop.fill", "bolt.fill", "flame.fill",
        "waveform.path.ecg", "pills.fill", "bandage.fill", "face.smiling",
        "sun.max.fill", "cloud.rain.fill", "bed.double.fill", "dumbbell.fill",
        "bicycle", "figure.run", "figure.yoga", "cross.fill",
        "star.fill", "exclamationmark.triangle.fill", "clock.fill", "circle.fill"
    ]

    var body: some View {
        NavigationStack {
            Form {
                nameSection
                typeSection
                workSection
                colorSection
                iconSection
                displaySection
            }
            // Sheet is on the Form — stable container, never recycled by List
            .sheet(item: $shiftSheetMode) { mode in
                ShiftEditorSheet(shift: mode.shift) { saved in
                    switch mode {
                    case .add:
                        workConfig.shifts.append(saved)
                    case .edit:
                        if let i = workConfig.shifts.firstIndex(where: { $0.id == saved.id }) {
                            workConfig.shifts[i] = saved
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Field" : "New Field")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { loadExisting() }
            .onChange(of: fieldType) { _, t in
                if t == .work { icon = "briefcase.fill" }
            }
        }
    }

    // MARK: - Form Sections

    private var nameSection: some View {
        Section("Name") {
            TextField("e.g. Headache, Exercise, Work…", text: $name)
        }
    }

    private var typeSection: some View {
        Section("Type") {
            ForEach(FieldType.allCases, id: \.self) { type in
                HStack {
                    Label(type.rawValue, systemImage: type.icon)
                    Spacer()
                    if fieldType == type {
                        Image(systemName: "checkmark").foregroundColor(.blue)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    fieldType     = type
                    connectPoints = (type == .scale || type == .number)
                }
            }
        }
    }

    private var colorSection: some View {
        Section("Color") {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible()), count: 8),
                spacing: 12
            ) {
                ForEach(palette, id: \.0) { item in
                    let pName  = item.0
                    let pColor = item.1
                    Circle()
                        .fill(pColor)
                        .frame(width: 32, height: 32)
                        .overlay(
                            Circle().stroke(
                                Color.primary.opacity(0.3),
                                lineWidth: colorName == pName ? 3 : 0
                            )
                        )
                        .scaleEffect(colorName == pName ? 1.15 : 1.0)
                        .onTapGesture {
                            withAnimation(.spring(duration: 0.2)) { colorName = pName }
                        }
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var iconSection: some View {
        Section("Icon") {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible()), count: 6),
                spacing: 12
            ) {
                ForEach(icons, id: \.self) { iconName in
                    Image(systemName: iconName)
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .background(
                            icon == iconName ? Color.blue.opacity(0.2) : Color(UIColor.systemGray6)
                        )
                        .cornerRadius(8)
                        .onTapGesture { icon = iconName }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var displaySection: some View {
        Section("Chart & Display") {
            if fieldType != .toggle && fieldType != .text && fieldType != .work {
                Toggle(isOn: $connectPoints) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Connect points on chart")
                        Text(
                            connectPoints
                                ? "Line drawn between all logged values"
                                : "Each value shown as an individual dot"
                        )
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                }
            }
            if isEditing {
                Toggle("Show in Today view", isOn: $isActive)
            }
        }
    }

    @ViewBuilder
    private var workSection: some View {
        if fieldType == .work {
            // Pass a callback so WorkConfigEditor never needs its own .sheet
            WorkConfigEditor(config: $workConfig) { mode in
                shiftSheetMode = mode
            }
        }
    }

    // MARK: - Helpers

    private func loadExisting() {
        guard let field = existingField else { return }
        name          = field.name
        icon          = field.icon
        colorName     = field.colorName
        fieldType     = field.fieldType
        isActive      = field.isActive
        connectPoints = field.connectPoints
        workConfig    = field.workConfig
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let wcData = fieldType == .work ? workConfig.toJSON() : nil

        if let field = existingField {
            field.name           = trimmed
            field.icon           = icon
            field.colorName      = colorName
            field.fieldType      = fieldType
            field.isActive       = isActive
            field.connectPoints  = connectPoints
            field.workConfigData = wcData
        } else {
            modelContext.insert(TrackerField(
                name:           trimmed,
                icon:           icon,
                colorName:      colorName,
                fieldType:      fieldType,
                order:          fields.count,
                connectPoints:  connectPoints,
                workConfigData: wcData
            ))
        }

        do { try modelContext.save() } catch { print("❌ Save error: \(error)") }
        dismiss()
    }
}
