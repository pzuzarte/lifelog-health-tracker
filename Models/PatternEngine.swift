import Foundation

// MARK: - Periodicity Result

struct PeriodicityResult: Identifiable {
    let id            = UUID()
    let field:          TrackerField
    let cycleDays:      Int       // detected cycle length in days
    let confidence:     Double    // 0–1
    let method:         Method

    enum Method {
        case autocorrelation   // numeric / scale fields
        case gapAnalysis       // toggle fields
    }

    var isSignificant: Bool { confidence >= 0.35 && cycleDays >= 3 }

    var headline: String {
        guard isSignificant else { return "No clear cycle detected" }
        if cycleDays == 7  { return "Weekly pattern (~7 days)" }
        if cycleDays == 14 { return "Bi-weekly pattern (~14 days)" }
        if cycleDays >= 26 && cycleDays <= 32 { return "Monthly cycle (~\(cycleDays) days)" }
        return "Cycle every ~\(cycleDays) days"
    }

    var confidenceLabel: String {
        switch confidence {
        case 0.7...:    return "Strong"
        case 0.5..<0.7: return "Moderate"
        case 0.35..<0.5: return "Weak"
        default:        return "Inconclusive"
        }
    }
}

// MARK: - Lag Correlation Result

struct LagResult: Identifiable {
    let id         = UUID()
    let field1:      TrackerField   // the "cause" field
    let field2:      TrackerField   // the "effect" field
    let lagDays:     Int            // how many days later the effect shows up
    let coefficient: Double         // Pearson r at this lag
    let sampleSize:  Int

    var absCoefficient: Double { abs(coefficient) }

    var isSignificant: Bool { sampleSize >= 10 && absCoefficient >= 0.25 }

    var headline: String {
        guard isSignificant else { return "No significant lag effect" }
        let dir = coefficient > 0 ? "higher" : "lower"
        let days = lagDays == 1 ? "next day" : "\(lagDays) days later"
        return "\(field2.name) tends to be \(dir) \(days)"
    }

    var strengthLabel: String {
        switch absCoefficient {
        case 0.7...:    return "Strong"
        case 0.4..<0.7: return "Moderate"
        default:        return "Weak"
        }
    }
}

// MARK: - Day-of-Week Pattern

struct DayOfWeekPattern: Identifiable {
    let id        = UUID()
    let field:      TrackerField
    let counts:     [Int]        // index 0 = Sunday … 6 = Saturday
    let peakDay:    Int
    let score:      Double       // normalised variance 0–1

    var isSignificant: Bool { score >= 0.25 }

    static let dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    var peakDayName: String { DayOfWeekPattern.dayNames[peakDay] }

    var headline: String {
        guard isSignificant else { return "Spread evenly across the week" }
        return "Peaks on \(peakDayName)s"
    }
}

// MARK: - Pattern Engine

enum PatternEngine {

    // MARK: Periodicity

    static func detectPeriodicity(
        field: TrackerField,
        entries: [LogEntry],
        maxLookbackDays: Int = 730
    ) -> PeriodicityResult? {
        let cal    = Calendar.current
        let cutoff = cal.date(byAdding: .day, value: -maxLookbackDays, to: Date())!
        let fe     = entries.filter { $0.fieldID == field.id && $0.date >= cutoff }

        guard fe.count >= 6 else { return nil }

        if field.fieldType == .toggle {
            return gapAnalysis(field: field, entries: fe)
        } else {
            return autocorrelationPeriodicity(field: field, entries: fe)
        }
    }

    private static func gapAnalysis(
        field: TrackerField,
        entries: [LogEntry]
    ) -> PeriodicityResult? {
        let cal   = Calendar.current
        // Cluster consecutive "true" days into episodes
        let trueDates = entries
            .filter { $0.value == "true" }
            .map    { cal.startOfDay(for: $0.date) }
            .sorted()

        guard trueDates.count >= 4 else { return nil }

        // Find start of each episode (gap > 2 days from previous)
        var episodeStarts: [Date] = [trueDates[0]]
        for i in 1 ..< trueDates.count {
            let gap = cal.dateComponents([.day], from: trueDates[i-1], to: trueDates[i]).day ?? 0
            if gap > 2 { episodeStarts.append(trueDates[i]) }
        }

        guard episodeStarts.count >= 3 else { return nil }

        // Gaps between episode starts
        var gaps: [Int] = []
        for i in 1 ..< episodeStarts.count {
            let g = cal.dateComponents([.day], from: episodeStarts[i-1], to: episodeStarts[i]).day ?? 0
            if g > 2 { gaps.append(g) }
        }
        guard !gaps.isEmpty else { return nil }

        let meanGap = Double(gaps.reduce(0, +)) / Double(gaps.count)
        let variance = gaps.map { pow(Double($0) - meanGap, 2) }.reduce(0, +) / Double(gaps.count)
        let stdDev  = sqrt(variance)

        // Confidence: lower variance relative to mean = more regular cycle
        let cv = stdDev / max(meanGap, 1)   // coefficient of variation
        let confidence = max(0, 1.0 - cv)

        return PeriodicityResult(
            field:      field,
            cycleDays:  Int(meanGap.rounded()),
            confidence: confidence,
            method:     .gapAnalysis
        )
    }

    private static func autocorrelationPeriodicity(
        field: TrackerField,
        entries: [LogEntry]
    ) -> PeriodicityResult? {
        let cal   = Calendar.current
        guard let minDate = entries.map({ cal.startOfDay(for: $0.date) }).min() else { return nil }

        let byDate: [Date: Double] = Dictionary(
            uniqueKeysWithValues:
                Dictionary(grouping: entries) { cal.startOfDay(for: $0.date) }
                .compactMap { (date, es) -> (Date, Double)? in
                    guard let v = Double(es.first?.value ?? "") else { return nil }
                    return (date, v)
                }
        )

        guard byDate.count >= 20 else { return nil }

        let totalDays = cal.dateComponents([.day], from: minDate, to: Date()).day ?? 0
        var series = (0...totalDays).map { offset -> Double in
            let d = cal.date(byAdding: .day, value: offset, to: minDate)!
            return byDate[d] ?? 0
        }

        // Mean-centre the series
        let mean = series.reduce(0, +) / Double(series.count)
        series = series.map { $0 - mean }

        // Autocorrelation for lags 3–90
        var bestLag  = 0
        var bestCorr = 0.0
        let maxLag   = min(90, series.count / 2)
        guard maxLag >= 3 else { return nil }

        for lag in 3...maxLag {
            let x = Array(series.dropLast(lag))
            let y = Array(series.dropFirst(lag))
            let r = pearson(x, y)
            if r > bestCorr {
                bestCorr = r
                bestLag  = lag
            }
        }

        guard bestLag > 0 else { return nil }

        return PeriodicityResult(
            field:      field,
            cycleDays:  bestLag,
            confidence: bestCorr,
            method:     .autocorrelation
        )
    }

    // MARK: Lag Correlation

    static func detectLagEffects(
        fields: [TrackerField],
        entries: [LogEntry],
        maxLag: Int = 7
    ) -> [LagResult] {
        let active = fields.filter { $0.isActive && $0.fieldType != .text }
        var results: [LagResult] = []

        for i in 0 ..< active.count {
            for j in 0 ..< active.count where i != j {
                for lag in 1...maxLag {
                    if let r = lagCorrelation(
                        cause:   active[i],
                        effect:  active[j],
                        lag:     lag,
                        entries: entries
                    ) {
                        results.append(r)
                    }
                }
            }
        }

        // Keep only the best lag per field pair
        var best: [String: LagResult] = [:]
        for r in results {
            let key = r.field1.id.uuidString + r.field2.id.uuidString
            if let existing = best[key] {
                if r.absCoefficient > existing.absCoefficient { best[key] = r }
            } else {
                best[key] = r
            }
        }

        return best.values
            .filter  { $0.isSignificant }
            .sorted  { $0.absCoefficient > $1.absCoefficient }
    }

    private static func lagCorrelation(
        cause:   TrackerField,
        effect:  TrackerField,
        lag:     Int,
        entries: [LogEntry]
    ) -> LagResult? {
        let cal = Calendar.current

        func numericByDate(_ fieldID: UUID) -> [Date: Double] {
            Dictionary(
                uniqueKeysWithValues:
                    Dictionary(grouping: entries.filter { $0.fieldID == fieldID }) {
                        cal.startOfDay(for: $0.date)
                    }.compactMap { (date, es) -> (Date, Double)? in
                        guard let e = es.first else { return nil }
                        if cause.fieldType == .toggle || effect.fieldType == .toggle {
                            return (date, e.value == "true" ? 1.0 : 0.0)
                        }
                        guard let v = Double(e.value) else { return nil }
                        return (date, v)
                    }
            )
        }

        let causeDates  = numericByDate(cause.id)
        let effectDates = numericByDate(effect.id)

        // Shift cause forward by `lag` days and find overlap with effect
        var pairs: [(Double, Double)] = []
        for (date, causeVal) in causeDates {
            let shiftedDate = cal.date(byAdding: .day, value: lag, to: date)!
            if let effectVal = effectDates[shiftedDate] {
                pairs.append((causeVal, effectVal))
            }
        }

        guard pairs.count >= 10 else { return nil }

        let x = pairs.map { $0.0 }
        let y = pairs.map { $0.1 }
        let r = pearson(x, y)

        guard abs(r) >= 0.2 else { return nil }

        return LagResult(
            field1:      cause,
            field2:      effect,
            lagDays:     lag,
            coefficient: r,
            sampleSize:  pairs.count
        )
    }

    // MARK: Day-of-Week

    static func detectDayOfWeekPatterns(
        fields:  [TrackerField],
        entries: [LogEntry]
    ) -> [DayOfWeekPattern] {
        fields
            .filter { $0.isActive }
            .compactMap { dayOfWeekPattern(field: $0, entries: entries) }
            .filter { $0.isSignificant }
    }

    private static func dayOfWeekPattern(
        field:   TrackerField,
        entries: [LogEntry]
    ) -> DayOfWeekPattern? {
        let cal = Calendar.current
        let fe  = entries.filter { $0.fieldID == field.id }
        guard fe.count >= 14 else { return nil }

        var counts = [Int](repeating: 0, count: 7)
        for entry in fe {
            let weekday = cal.component(.weekday, from: entry.date) - 1  // 0=Sun
            if entry.value == "true" || entry.value != "false" {
                counts[weekday] += 1
            }
        }

        let total  = counts.reduce(0, +)
        guard total > 0 else { return nil }

        let expected = Double(total) / 7.0
        let variance = counts.map { pow(Double($0) - expected, 2) }.reduce(0, +) / 7.0
        let score    = min(1.0, variance / (expected * expected))

        let peakDay = counts.indices.max(by: { counts[$0] < counts[$1] }) ?? 0

        return DayOfWeekPattern(
            field:   field,
            counts:  counts,
            peakDay: peakDay,
            score:   score
        )
    }

    // MARK: Helpers

    static func pearson(_ x: [Double], _ y: [Double]) -> Double {
        guard x.count == y.count, x.count > 1 else { return 0 }
        let n  = Double(x.count)
        let mx = x.reduce(0, +) / n
        let my = y.reduce(0, +) / n
        let num  = zip(x, y).reduce(0.0) { $0 + ($1.0 - mx) * ($1.1 - my) }
        let dx   = sqrt(x.reduce(0.0) { $0 + pow($1 - mx, 2) })
        let dy   = sqrt(y.reduce(0.0) { $0 + pow($1 - my, 2) })
        guard dx * dy > 0 else { return 0 }
        return num / (dx * dy)
    }
}
