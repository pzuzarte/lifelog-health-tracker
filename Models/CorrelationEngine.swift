import Foundation

// MARK: - Result model

struct CorrelationResult: Identifiable {
    let id = UUID()
    let field1: TrackerField
    let field2: TrackerField
    let coefficient: Double   // Pearson r, normalised effect, or Jaccard index
    let sampleSize: Int
    let type: ResultType

    enum ResultType {
        case numericNumeric   // Pearson r  (-1…1)
        case toggleNumeric    // (mean_with - mean_without) / scale  (-1…1)
        case toggleToggle     // Jaccard co-occurrence index  (0…1)
    }

    var absCoefficient: Double { abs(coefficient) }

    var strengthLabel: String {
        switch absCoefficient {
        case 0.7...:       return "Strong"
        case 0.4..<0.7:    return "Moderate"
        case 0.2..<0.4:    return "Weak"
        default:           return "Very weak"
        }
    }

    var directionLabel: String {
        switch type {
        case .numericNumeric:
            return coefficient >= 0 ? "positive" : "negative"
        case .toggleNumeric:
            return coefficient >= 0 ? "higher when on" : "lower when on"
        case .toggleToggle:
            return "co-occurrence"
        }
    }

    var isSignificant: Bool {
        sampleSize >= 10 && absCoefficient >= 0.2
    }

    /// One-line plain-English description
    var headline: String {
        guard isSignificant else { return "Not enough overlapping data yet" }
        switch type {
        case .numericNumeric:
            let arrow = coefficient >= 0 ? "↑" : "↓"
            return "\(strengthLabel) \(directionLabel) relationship \(arrow)"
        case .toggleNumeric:
            let dir = coefficient >= 0 ? "tends to be higher" : "tends to be lower"
            return "\(field2.name) \(dir) on \(field1.name) days"
        case .toggleToggle:
            return "\(strengthLabel) co-occurrence (\(Int(coefficient * 100))% overlap)"
        }
    }
}

// MARK: - Engine

enum CorrelationEngine {

    /// Compute all pairwise correlations for non-text active fields.
    static func computeAll(
        fields: [TrackerField],
        entries: [LogEntry]
    ) -> [CorrelationResult] {
        let active = fields.filter { $0.isActive && $0.fieldType != .text }
        var results: [CorrelationResult] = []

        for i in 0 ..< active.count {
            for j in (i + 1) ..< active.count {
                if let r = compute(field1: active[i], field2: active[j], entries: entries) {
                    results.append(r)
                }
            }
        }

        // Sort: significant first, then by abs coefficient descending
        return results.sorted {
            if $0.isSignificant != $1.isSignificant { return $0.isSignificant }
            return $0.absCoefficient > $1.absCoefficient
        }
    }

    // MARK: Dispatch

    static func compute(
        field1: TrackerField,
        field2: TrackerField,
        entries: [LogEntry]
    ) -> CorrelationResult? {
        let t1 = field1.fieldType
        let t2 = field2.fieldType
        let isNumeric: (FieldType) -> Bool = { $0 == .scale || $0 == .number }

        if t1 == .toggle && t2 == .toggle {
            return toggleToggle(f1: field1, f2: field2, entries: entries)
        } else if t1 == .toggle && isNumeric(t2) {
            return toggleNumeric(toggle: field1, numeric: field2, entries: entries)
        } else if isNumeric(t1) && t2 == .toggle {
            return toggleNumeric(toggle: field2, numeric: field1, entries: entries)
        } else if isNumeric(t1) && isNumeric(t2) {
            return numericNumeric(f1: field1, f2: field2, entries: entries)
        }
        return nil
    }

    // MARK: Numeric – Numeric (Pearson r)

    private static func numericNumeric(
        f1: TrackerField,
        f2: TrackerField,
        entries: [LogEntry]
    ) -> CorrelationResult? {
        let pairs = alignedPairs(f1: f1, f2: f2, entries: entries)
        guard pairs.count >= 10 else { return nil }

        let x = pairs.map { $0.0 }
        let y = pairs.map { $0.1 }
        let r = pearson(x, y)

        return CorrelationResult(
            field1: f1, field2: f2,
            coefficient: r,
            sampleSize: pairs.count,
            type: .numericNumeric
        )
    }

    // MARK: Toggle – Numeric (normalised mean difference)

    private static func toggleNumeric(
        toggle: TrackerField,
        numeric: TrackerField,
        entries: [LogEntry]
    ) -> CorrelationResult? {
        let cal = Calendar.current

        let onDates = Set(
            entries
                .filter { $0.fieldID == toggle.id && $0.value == "true" }
                .map { cal.startOfDay(for: $0.date) }
        )

        let numericByDate: [Date: Double] = Dictionary(
            uniqueKeysWithValues:
                Dictionary(grouping: entries.filter { $0.fieldID == numeric.id }) {
                    cal.startOfDay(for: $0.date)
                }.compactMap { (date, es) -> (Date, Double)? in
                    guard let v = Double(es.first?.value ?? "") else { return nil }
                    return (date, v)
                }
        )

        let valuesOn  = numericByDate.filter {  onDates.contains($0.key) }.map { $0.value }
        let valuesOff = numericByDate.filter { !onDates.contains($0.key) }.map { $0.value }

        guard valuesOn.count >= 5, valuesOff.count >= 5 else { return nil }

        let meanOn  = valuesOn.reduce(0, +)  / Double(valuesOn.count)
        let meanOff = valuesOff.reduce(0, +) / Double(valuesOff.count)
        let scale   = max(meanOn, meanOff, 1.0)
        let coeff   = (meanOn - meanOff) / scale

        return CorrelationResult(
            field1: toggle, field2: numeric,
            coefficient: coeff,
            sampleSize: valuesOn.count + valuesOff.count,
            type: .toggleNumeric
        )
    }

    // MARK: Toggle – Toggle (Jaccard index)

    private static func toggleToggle(
        f1: TrackerField,
        f2: TrackerField,
        entries: [LogEntry]
    ) -> CorrelationResult? {
        let cal = Calendar.current

        let dates1 = Set(
            entries.filter { $0.fieldID == f1.id && $0.value == "true" }
                .map { cal.startOfDay(for: $0.date) }
        )
        let dates2 = Set(
            entries.filter { $0.fieldID == f2.id && $0.value == "true" }
                .map { cal.startOfDay(for: $0.date) }
        )

        let union = dates1.union(dates2)
        guard union.count >= 5 else { return nil }

        let jaccard = Double(dates1.intersection(dates2).count) / Double(union.count)

        return CorrelationResult(
            field1: f1, field2: f2,
            coefficient: jaccard,
            sampleSize: union.count,
            type: .toggleToggle
        )
    }

    // MARK: Helpers

    private static func alignedPairs(
        f1: TrackerField,
        f2: TrackerField,
        entries: [LogEntry]
    ) -> [(Double, Double)] {
        let cal = Calendar.current

        func byDate(_ fieldID: UUID) -> [Date: Double] {
            Dictionary(
                uniqueKeysWithValues:
                    Dictionary(grouping: entries.filter { $0.fieldID == fieldID }) {
                        cal.startOfDay(for: $0.date)
                    }.compactMap { (date, es) -> (Date, Double)? in
                        guard let v = Double(es.first?.value ?? "") else { return nil }
                        return (date, v)
                    }
            )
        }

        let d1 = byDate(f1.id)
        let d2 = byDate(f2.id)

        return Set(d1.keys).intersection(Set(d2.keys)).compactMap { date in
            guard let v1 = d1[date], let v2 = d2[date] else { return nil }
            return (v1, v2)
        }
    }

    private static func pearson(_ x: [Double], _ y: [Double]) -> Double {
        let n   = Double(x.count)
        let mx  = x.reduce(0, +) / n
        let my  = y.reduce(0, +) / n
        let num = zip(x, y).reduce(0.0) { $0 + ($1.0 - mx) * ($1.1 - my) }
        let dx  = sqrt(x.reduce(0.0) { $0 + pow($1 - mx, 2) })
        let dy  = sqrt(y.reduce(0.0) { $0 + pow($1 - my, 2) })
        guard dx * dy > 0 else { return 0 }
        return num / (dx * dy)
    }
}
