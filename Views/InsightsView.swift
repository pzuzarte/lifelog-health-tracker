import SwiftUI
import SwiftData
import Charts

struct InsightsView: View {
    @Query(sort: \TrackerField.order) private var fields:     [TrackerField]
    @Query                           private var allEntries:  [LogEntry]

    @State private var results:        [CorrelationResult]  = []
    @State private var periodicities:  [PeriodicityResult]  = []
    @State private var lagResults:     [LagResult]          = []
    @State private var dowPatterns:    [DayOfWeekPattern]   = []
    @State private var selectedResult: CorrelationResult?   = nil
    @State private var isComputing:    Bool                 = false

    var body: some View {
        NavigationStack {
            Group {
                if isComputing {
                    computingView
                } else if results.isEmpty {
                    emptyState
                } else {
                    resultsList
                }
            }
            .navigationTitle("Insights")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button {
                        recompute()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .onAppear { recompute() }
            .onChange(of: allEntries.count) { recompute() }
            .sheet(item: $selectedResult) { result in
                CorrelationDetailView(result: result, allEntries: Array(allEntries))
            }
        }
    }

    private func recompute() {
        isComputing = true
        let f = Array(fields)
        let e = Array(allEntries)
        Task.detached(priority: .userInitiated) {
            let corr  = CorrelationEngine.computeAll(fields: f, entries: e)
            let peri  = f.compactMap { PatternEngine.detectPeriodicity(field: $0, entries: e) }
            let lags  = PatternEngine.detectLagEffects(fields: f, entries: e)
            let dow   = PatternEngine.detectDayOfWeekPatterns(fields: f, entries: e)
            await MainActor.run {
                results       = corr
                periodicities = peri
                lagResults    = lags
                dowPatterns   = dow
                isComputing   = false
            }
        }
    }

    // MARK: - Views

    private var computingView: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Analysing your data…")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultsList: some View {
        List {
            Section {
                Text("Relationships are calculated purely from your logged data — no assumptions are made about which fields should be related.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            let significant   = results.filter { $0.isSignificant }
            let insignificant = results.filter { !$0.isSignificant }

            if !significant.isEmpty {
                Section("Relationships Found (\(significant.count))") {
                    ForEach(significant) { result in
                        CorrelationRow(result: result)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedResult = result }
                    }
                }
            }

            if !insignificant.isEmpty {
                Section("Need More Data (\(insignificant.count))") {
                    ForEach(insignificant) { result in
                        CorrelationRow(result: result)
                    }
                }
            }

            // Cycles
            let sigPeri = periodicities.filter { $0.isSignificant }
            if !sigPeri.isEmpty {
                Section("Cycles & Periodicity") {
                    ForEach(sigPeri) { p in
                        PeriodicityRow(result: p)
                    }
                }
            }

            // Lag effects
            if !lagResults.isEmpty {
                Section("Delayed Effects") {
                    ForEach(lagResults) { lag in
                        LagRow(result: lag)
                    }
                }
            }

            // Day-of-week
            if !dowPatterns.isEmpty {
                Section("Day-of-Week Patterns") {
                    ForEach(dowPatterns) { p in
                        DayOfWeekRow(pattern: p)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.dots.scatter")
                .font(.system(size: 52))
                .foregroundColor(.secondary)
            Text("No insights yet")
                .font(.headline)
            Text("Keep logging data in multiple fields — insights will appear automatically once there is enough data to analyse.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
    }
}

// MARK: - Correlation row

struct CorrelationRow: View {
    let result: CorrelationResult

    private var strengthColor: Color {
        guard result.isSignificant else { return .secondary }
        switch result.absCoefficient {
        case 0.7...:    return .green
        case 0.4..<0.7: return .orange
        default:        return .yellow
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            fieldBadge(result.field1)

            VStack(spacing: 4) {
                if result.isSignificant {
                    directionIcon
                    Text(result.strengthLabel)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(strengthColor)
                } else {
                    Image(systemName: "ellipsis")
                        .foregroundColor(.secondary)
                    Text("More data needed")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            fieldBadge(result.field2)

            if result.isSignificant {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var directionIcon: some View {
        switch result.type {
        case .toggleToggle:
            Image(systemName: "arrow.left.and.right")
                .foregroundColor(strengthColor)
        case .numericNumeric, .toggleNumeric:
            Image(systemName: result.coefficient >= 0
                  ? "arrow.up.right"
                  : "arrow.down.right")
                .foregroundColor(strengthColor)
        }
    }

    private func fieldBadge(_ field: TrackerField) -> some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(field.color.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: field.icon)
                    .foregroundColor(field.color)
            }
            Text(field.name)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(width: 64)
    }
}

// MARK: - Detail view

struct CorrelationDetailView: View {
    let result:     CorrelationResult
    let allEntries: [LogEntry]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    headerCard
                    chartSection
                    statsSection
                    interpretationSection
                }
                .padding()
            }
            .navigationTitle("Relationship Detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    // MARK: Header

    private var headerCard: some View {
        HStack(spacing: 0) {
            Spacer()
            fieldLabel(result.field1)
            Spacer()
            VStack(spacing: 4) {
                Image(systemName: "arrow.left.and.right")
                    .foregroundColor(.secondary)
                if result.isSignificant {
                    Text(result.strengthLabel)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(strengthColor)
                }
            }
            Spacer()
            fieldLabel(result.field2)
            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    // MARK: Chart

    @ViewBuilder
    private var chartSection: some View {
        switch result.type {
        case .numericNumeric:
            scatterPlot
        case .toggleNumeric:
            meanComparisonChart
        case .toggleToggle:
            coOccurrenceChart
        }
    }

    private var scatterPlot: some View {
        let pairs = alignedPairs()
        return VStack(alignment: .leading, spacing: 8) {
            Text("Scatter Plot")
                .font(.headline)
            Chart {
                ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                    PointMark(
                        x: .value(result.field1.name, pair.0),
                        y: .value(result.field2.name, pair.1)
                    )
                    .foregroundStyle(result.field1.color.opacity(0.7))
                }
            }
            .frame(height: 220)
            .chartXAxisLabel(result.field1.name)
            .chartYAxisLabel(result.field2.name)
        }
    }

    private var meanComparisonChart: some View {
        let toggle  = result.field1.fieldType == .toggle ? result.field1 : result.field2
        let numeric = result.field1.fieldType == .toggle ? result.field2 : result.field1

        let (meanOn, meanOff) = toggleMeans(toggle: toggle, numeric: numeric)

        struct Bar: Identifiable {
            let id = UUID(); let label: String; let value: Double; let color: Color
        }
        let bars = [
            Bar(label: "\(toggle.name): Yes", value: meanOn,  color: toggle.color),
            Bar(label: "\(toggle.name): No",  value: meanOff, color: Color(.systemGray4))
        ]

        return VStack(alignment: .leading, spacing: 8) {
            Text("Average \(numeric.name)")
                .font(.headline)
            Chart(bars) { bar in
                BarMark(
                    x: .value("Condition", bar.label),
                    y: .value("Mean",      bar.value)
                )
                .foregroundStyle(bar.color)
                .annotation(position: .top) {
                    Text(String(format: "%.1f", bar.value))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(height: 180)
        }
    }

    private var coOccurrenceChart: some View {
        let cal    = Calendar.current
        let dates1 = Set(allEntries.filter { $0.fieldID == result.field1.id && $0.value == "true" }.map { cal.startOfDay(for: $0.date) })
        let dates2 = Set(allEntries.filter { $0.fieldID == result.field2.id && $0.value == "true" }.map { cal.startOfDay(for: $0.date) })
        let both   = dates1.intersection(dates2).count
        let only1  = dates1.subtracting(dates2).count
        let only2  = dates2.subtracting(dates1).count

        struct Seg: Identifiable {
            let id = UUID(); let label: String; let count: Int; let color: Color
        }
        let segs = [
            Seg(label: "Both",              count: both,  color: .purple),
            Seg(label: result.field1.name,  count: only1, color: result.field1.color),
            Seg(label: result.field2.name,  count: only2, color: result.field2.color)
        ]

        return VStack(alignment: .leading, spacing: 8) {
            Text("Days Logged")
                .font(.headline)
            Chart(segs) { seg in
                BarMark(
                    x: .value("Category", seg.label),
                    y: .value("Days",     seg.count)
                )
                .foregroundStyle(seg.color)
                .annotation(position: .top) {
                    Text("\(seg.count)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(height: 180)
        }
    }

    // MARK: Stats

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Statistics")
                .font(.headline)
            HStack(spacing: 16) {
                statPill(label: "Sample size", value: "\(result.sampleSize) days")
                statPill(label: "Coefficient",
                         value: String(format: "%.2f", result.coefficient))
                statPill(label: "Strength",    value: result.strengthLabel)
            }
        }
    }

    private func statPill(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(8)
    }

    // MARK: Interpretation

    private var interpretationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What this means")
                .font(.headline)
            Text(interpretationText)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("⚠️ Correlation does not imply causation. This analysis only identifies patterns in your logged data.")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 4)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private var interpretationText: String {
        guard result.isSignificant else {
            return "There is not yet enough overlapping data to identify a meaningful pattern between \(result.field1.name) and \(result.field2.name). Keep logging and check back later."
        }
        switch result.type {
        case .numericNumeric:
            let dir = result.coefficient >= 0 ? "tend to rise together" : "tend to move in opposite directions"
            return "\(result.field1.name) and \(result.field2.name) \(dir) (r = \(String(format: "%.2f", result.coefficient))). This is a \(result.strengthLabel.lowercased()) \(result.directionLabel) relationship based on \(result.sampleSize) days of shared data."
        case .toggleNumeric:
            let toggle  = result.field1.fieldType == .toggle ? result.field1 : result.field2
            let numeric = result.field1.fieldType == .toggle ? result.field2 : result.field1
            let (meanOn, meanOff) = toggleMeans(toggle: toggle, numeric: numeric)
            let dir = result.coefficient >= 0 ? "higher" : "lower"
            return "On days when \(toggle.name) is logged, \(numeric.name) averages \(String(format: "%.1f", meanOn)) — compared to \(String(format: "%.1f", meanOff)) on other days. That is \(dir) by \(String(format: "%.0f%%", abs(result.coefficient) * 100))."
        case .toggleToggle:
            return "\(result.field1.name) and \(result.field2.name) occur on the same day \(Int(result.coefficient * 100))% of the time when either is logged. This is a \(result.strengthLabel.lowercased()) co-occurrence pattern."
        }
    }

    // MARK: Helpers

    private var strengthColor: Color {
        switch result.absCoefficient {
        case 0.7...:    return .green
        case 0.4..<0.7: return .orange
        default:        return .yellow
        }
    }

    private func fieldLabel(_ field: TrackerField) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(field.color.opacity(0.15)).frame(width: 48, height: 48)
                Image(systemName: field.icon).foregroundColor(field.color).font(.title3)
            }
            Text(field.name).font(.caption).multilineTextAlignment(.center)
        }
        .frame(width: 80)
    }

    private func alignedPairs() -> [(Double, Double)] {
        let cal = Calendar.current
        func byDate(_ id: UUID) -> [Date: Double] {
            Dictionary(
                uniqueKeysWithValues:
                    Dictionary(grouping: allEntries.filter { $0.fieldID == id }) {
                        cal.startOfDay(for: $0.date)
                    }.compactMap { (date, es) -> (Date, Double)? in
                        guard let v = Double(es.first?.value ?? "") else { return nil }
                        return (date, v)
                    }
            )
        }
        let d1 = byDate(result.field1.id)
        let d2 = byDate(result.field2.id)
        return Set(d1.keys).intersection(Set(d2.keys)).compactMap { date in
            guard let v1 = d1[date], let v2 = d2[date] else { return nil }
            return (v1, v2)
        }
    }

    private func toggleMeans(toggle: TrackerField, numeric: TrackerField) -> (Double, Double) {
        let cal    = Calendar.current
        let onDays = Set(allEntries.filter { $0.fieldID == toggle.id && $0.value == "true" }.map { cal.startOfDay(for: $0.date) })
        let numByDate: [Date: Double] = Dictionary(
            uniqueKeysWithValues:
                Dictionary(grouping: allEntries.filter { $0.fieldID == numeric.id }) {
                    cal.startOfDay(for: $0.date)
                }.compactMap { (date, es) -> (Date, Double)? in
                    guard let v = Double(es.first?.value ?? "") else { return nil }
                    return (date, v)
                }
        )
        let on  = numByDate.filter {  onDays.contains($0.key) }.map { $0.value }
        let off = numByDate.filter { !onDays.contains($0.key) }.map { $0.value }
        let meanOn  = on.isEmpty  ? 0 : on.reduce(0,  +) / Double(on.count)
        let meanOff = off.isEmpty ? 0 : off.reduce(0, +) / Double(off.count)
        return (meanOn, meanOff)
    }
}

// MARK: - Periodicity Row

struct PeriodicityRow: View {
    let result: PeriodicityResult

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(result.field.color.opacity(0.15)).frame(width: 40, height: 40)
                Image(systemName: result.field.icon).foregroundColor(result.field.color)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(result.field.name).font(.subheadline).fontWeight(.medium)
                Text(result.headline).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(result.cycleDays)d")
                    .font(.subheadline).fontWeight(.semibold)
                    .foregroundColor(result.field.color)
                Text(result.confidenceLabel)
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Lag Row

struct LagRow: View {
    let result: LagResult

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(result.field1.color.opacity(0.15)).frame(width: 36, height: 36)
                Image(systemName: result.field1.icon).foregroundColor(result.field1.color).font(.caption)
            }
            Image(systemName: "arrow.right").font(.caption2).foregroundColor(.secondary)
            Text("+\(result.lagDays)d").font(.caption2).foregroundColor(.secondary)
            Image(systemName: "arrow.right").font(.caption2).foregroundColor(.secondary)
            ZStack {
                Circle().fill(result.field2.color.opacity(0.15)).frame(width: 36, height: 36)
                Image(systemName: result.field2.icon).foregroundColor(result.field2.color).font(.caption)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(result.headline).font(.caption).foregroundColor(.secondary)
                Text("\(result.strengthLabel) · \(result.sampleSize) days")
                    .font(.caption2).foregroundColor(.secondary)
            }
            .padding(.leading, 4)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Day-of-Week Row

struct DayOfWeekRow: View {
    let pattern: DayOfWeekPattern

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(pattern.field.color.opacity(0.15)).frame(width: 36, height: 36)
                    Image(systemName: pattern.field.icon).foregroundColor(pattern.field.color).font(.caption)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(pattern.field.name).font(.subheadline).fontWeight(.medium)
                    Text(pattern.headline).font(.caption).foregroundColor(.secondary)
                }
            }
            HStack(spacing: 4) {
                let maxCount = pattern.counts.max() ?? 1
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(i == pattern.peakDay
                                  ? pattern.field.color
                                  : pattern.field.color.opacity(0.25))
                            .frame(
                                width: 28,
                                height: maxCount > 0
                                    ? max(4, CGFloat(pattern.counts[i]) / CGFloat(maxCount) * 36)
                                    : 4
                            )
                        Text(DayOfWeekPattern.dayNames[i])
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .bottom)
                }
            }
            .frame(height: 52)
        }
        .padding(.vertical, 4)
    }
}
