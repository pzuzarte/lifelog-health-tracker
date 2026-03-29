import SwiftUI
import SwiftData

struct CalendarView: View {
    @Query private var allEntries: [LogEntry]
    @Query(sort: \TrackerField.order) private var fields: [TrackerField]

    @State private var selectedDate: Date   = Date()
    @State private var displayedMonth: Date = Date()
    @State private var showingAddEntry      = false

    private let calendar = Calendar.current

    private var daysInMonth: [Date?] {
        guard
            let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)),
            let range      = calendar.range(of: .day, in: .month, for: monthStart)
        else { return [] }

        let firstWeekday = calendar.component(.weekday, from: monthStart) - 1
        var days: [Date?] = Array(repeating: nil, count: firstWeekday)
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                days.append(date)
            }
        }
        return days
    }

    private func entries(for date: Date) -> [LogEntry] {
        let start = calendar.startOfDay(for: date)
        let end   = calendar.date(byAdding: .day, value: 1, to: start)!
        return allEntries.filter { $0.date >= start && $0.date < end }
    }

    private var selectedEntries: [LogEntry] {
        entries(for: selectedDate).sorted { $0.date < $1.date }
    }

    private let monthFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "MMMM yyyy"; return f
    }()
    private let dayFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "EEEE, MMMM d"; return f
    }()
    private let timeFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .none; f.timeStyle = .short; return f
    }()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                monthHeader
                weekdayLabels
                calendarGrid
                Divider()
                dayDetail
            }
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingAddEntry = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddEntry) {
                DayLogSheet(date: selectedDate)
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            Button { changeMonth(by: -1) } label: { Image(systemName: "chevron.left").font(.title3) }
            Spacer()
            Text(monthFormatter.string(from: displayedMonth)).font(.title3).fontWeight(.semibold)
            Spacer()
            Button { changeMonth(by: 1) } label: { Image(systemName: "chevron.right").font(.title3) }
        }
        .padding()
    }

    private var weekdayLabels: some View {
        HStack {
            ForEach(["S","M","T","W","T","F","S"], id: \.self) { label in
                Text(label).font(.caption).fontWeight(.medium).foregroundColor(.secondary).frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal)
    }

    private var calendarGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
            ForEach(Array(daysInMonth.enumerated()), id: \.offset) { item in
                if let date = item.element { dayCell(for: date) } else { Color.clear.frame(height: 44) }
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func dayCell(for date: Date) -> some View {
        let dayEntries = entries(for: date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday    = calendar.isDateInToday(date)

        return Button { selectedDate = date } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.system(size: 15))
                    .fontWeight(isToday ? .bold : .regular)
                    .foregroundColor(isSelected ? .white : (isToday ? .blue : .primary))
                    .frame(width: 32, height: 32)
                    .background(isSelected ? Color.blue : Color.clear)
                    .clipShape(Circle())

                HStack(spacing: 2) {
                    ForEach(dotColors(for: dayEntries).prefix(3), id: \.self) { colorName in
                        Circle().fill(colorForName(colorName)).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 6)
            }
        }
        .buttonStyle(.plain)
    }

    private var dayDetail: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(dayFormatter.string(from: selectedDate)).font(.headline)
                Spacer()
                Button { showingAddEntry = true } label: {
                    Label("Log entry", systemImage: "square.and.pencil").font(.subheadline)
                }
            }
            .padding(.horizontal).padding(.top, 12).padding(.bottom, 8)

            if selectedEntries.isEmpty {
                Text("No entries logged — tap + to add one.")
                    .foregroundColor(.secondary).font(.subheadline).padding(.horizontal)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(selectedEntries) { entry in
                            HStack(alignment: .center, spacing: 12) {
                                if let field = fields.first(where: { $0.id == entry.fieldID }) {
                                    Image(systemName: field.icon).foregroundColor(field.color).frame(width: 24)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.fieldName).font(.subheadline)
                                    Text(entry.isAllDay ? "All day" : timeFormatter.string(from: entry.date))
                                        .font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(formattedValue(entry)).font(.subheadline).foregroundColor(.secondary)
                            }
                            .padding(.horizontal).padding(.vertical, 8)
                            Divider().padding(.leading, 48)
                        }
                    }
                }
            }
            Spacer()
        }
    }

    private func dotColors(for entries: [LogEntry]) -> [String] {
        entries.compactMap { entry in fields.first(where: { $0.id == entry.fieldID })?.colorName }
    }

    private func colorForName(_ name: String) -> Color {
        switch name {
        case "red": return .red; case "orange": return .orange; case "yellow": return .yellow
        case "green": return .green; case "blue": return .blue; case "purple": return .purple
        case "pink": return .pink; case "teal": return .teal; default: return .blue
        }
    }

    private func formattedValue(_ entry: LogEntry) -> String {
        switch entry.value { case "true": return "Yes"; case "false": return "No"; default: return entry.value }
    }

    private func changeMonth(by value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth) {
            displayedMonth = newMonth
        }
    }
}
