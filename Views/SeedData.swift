import SwiftUI
import SwiftData

// MARK: - Seed Data View

struct SeedDataView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var fields:  [TrackerField]
    @Query private var entries: [LogEntry]

    @State private var isGenerating   = false
    @State private var progress:      Double = 0
    @State private var isDone         = false
    @State private var showConfirm    = false
    @State private var showClearConfirm = false

    var body: some View {
        Section(header: Text("Developer")) {
            if isDone {
                Label("Sample data generated!", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
            } else if isGenerating {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Generating 2 years of data…")
                        .font(.subheadline)
                    ProgressView(value: progress)
                        .tint(.blue)
                    Text("\(Int(progress * 100))%")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            } else {
                Button {
                    showConfirm = true
                } label: {
                    Label("Generate 2-Year Sample Data", systemImage: "wand.and.stars")
                }
            }

            if !entries.isEmpty && !isGenerating {
                Button("Clear All Data", role: .destructive) {
                    showClearConfirm = true
                }
            }
        }
        .confirmationDialog(
            "This will add sample fields and 730 days of log entries. Continue?",
            isPresented: $showConfirm,
            titleVisibility: .visible
        ) {
            Button("Generate Data") { Task { await generate() } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Delete all fields and every log entry? This cannot be undone.",
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Everything", role: .destructive) {
                clearAll()
                isDone = false
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Generate (background)

    private func generate() async {
        await MainActor.run {
            isGenerating = true
            isDone       = false
            progress     = 0
            clearAll()
        }

        let container = modelContext.container

        await Task.detached(priority: .userInitiated) {
            let bgContext = ModelContext(container)

            // -- Create fields --
            let headache = TrackerField(name: "Headache",        icon: "brain.head.profile",            colorName: "red",    fieldType: .toggle, order: 0)
            let exercise = TrackerField(name: "Exercise",         icon: "figure.run",                    colorName: "green",  fieldType: .toggle, order: 1)
            let mood     = TrackerField(name: "Mood",             icon: "face.smiling",                  colorName: "yellow", fieldType: .scale,  order: 2)
            let sleep    = TrackerField(name: "Sleep Quality",    icon: "bed.double.fill",               colorName: "purple", fieldType: .scale,  order: 3)
            let energy   = TrackerField(name: "Energy Level",     icon: "bolt.fill",                     colorName: "orange", fieldType: .scale,  order: 4)
            let migraine = TrackerField(name: "Migraine",         icon: "exclamationmark.triangle.fill",  colorName: "pink",  fieldType: .toggle, order: 5)
            let water    = TrackerField(name: "Water (glasses)",  icon: "drop.fill",                     colorName: "teal",   fieldType: .number, order: 6)
            let period   = TrackerField(name: "Period",           icon: "drop.fill",                     colorName: "red",    fieldType: .toggle, order: 7)
            let cramps   = TrackerField(name: "Cramps",           icon: "waveform.path.ecg",             colorName: "pink",   fieldType: .scale,  order: 8)
            let pms      = TrackerField(name: "PMS",              icon: "exclamationmark.circle.fill",   colorName: "purple", fieldType: .toggle, order: 9)

            [headache, exercise, mood, sleep, energy, migraine, water, period, cramps, pms].forEach { bgContext.insert($0) }

            // -- Build menstrual cycle map --
            // Cycle length varies 26-32 days; period lasts 3-6 days
            let calendar  = Calendar.current
            let today     = calendar.startOfDay(for: Date())
            var rng       = SeededRandom(seed: 42)
            let totalDays = 730

            // Build a set of cycle-day offsets from today (negative = past)
            // cycleDay 0 = first day of period
            var cyclePhaseMap: [Int: CyclePhase] = [:] // dayOffset -> phase
            var dayInCycle  = 0
            var cycleLength = 28
            var periodLen   = 5
            var cursor      = -(totalDays - 1)

            while cursor <= 0 {
                periodLen   = Int.random(in: 3...6)
                cycleLength = Int.random(in: 26...32)

                for cd in 0..<cycleLength {
                    let off = cursor + cd
                    if off > 0 { break }
                    if cd < periodLen {
                        cyclePhaseMap[off] = .period(day: cd + 1)
                    } else if cd >= cycleLength - 5 {
                        cyclePhaseMap[off] = .pms
                    } else if cd >= 12 && cd <= 16 {
                        cyclePhaseMap[off] = .ovulation
                    } else {
                        cyclePhaseMap[off] = .follicular
                    }
                }
                cursor += cycleLength
            }

            // -- Generate 730 days --
            for i in 0..<totalDays {
                let dayOffset = i - (totalDays - 1)
                guard let date = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }

                let dayOfWeek  = calendar.component(.weekday, from: date)
                let isWeekend  = dayOfWeek == 1 || dayOfWeek == 7
                let phase      = cyclePhaseMap[dayOffset] ?? .follicular
                let isPeriod   = phase.isPeriod
                let isPMS      = phase == .pms
                let hormoneHit = isPeriod || isPMS  // days with hormonal effects

                // Sleep quality (worse during period/PMS)
                let baseSleep  = isWeekend ? 6.5 : 7.5
                let sleepAdj   = hormoneHit ? -1.2 : 0.0
                let sleepScore = clamp(Int((baseSleep + sleepAdj + rng.nextGaussian(sigma: 1.5)).rounded()), 1, 10)
                bgContext.insert(makeEntry(field: sleep, value: String(sleepScore), date: date))

                // Energy (correlates with sleep, lower during period)
                let baseEnergy  = Double(sleepScore) * 0.7 + 2.0 - (isPeriod ? 1.5 : 0.0)
                let energyScore = clamp(Int((baseEnergy + rng.nextGaussian(sigma: 1.2)).rounded()), 1, 10)
                bgContext.insert(makeEntry(field: energy, value: String(energyScore), date: date))

                // Exercise (less during period)
                let exerciseChance = isPeriod ? 0.15 : (isWeekend ? 0.25 : 0.55)
                let didExercise    = rng.nextDouble() < exerciseChance
                if didExercise {
                    bgContext.insert(makeEntry(field: exercise, value: "true", date: date))
                }

                // Mood (lower during PMS/period, boosted by exercise)
                let moodAdj   = isPMS ? -2.0 : (isPeriod ? -1.0 : 0.0)
                let baseMood  = Double(sleepScore) * 0.5 + (didExercise ? 1.5 : 0.0) + 2.0 + moodAdj
                let moodScore = clamp(Int((baseMood + rng.nextGaussian(sigma: 1.0)).rounded()), 1, 10)
                bgContext.insert(makeEntry(field: mood, value: String(moodScore), date: date))

                // Headache (much more likely during PMS/period)
                let headacheChance = 0.08
                    + (sleepScore < 5 ? 0.12 : 0.0)
                    + (energyScore < 4 ? 0.08 : 0.0)
                    + (isPMS    ? 0.25 : 0.0)
                    + (isPeriod ? 0.18 : 0.0)
                if rng.nextDouble() < headacheChance {
                    bgContext.insert(makeEntry(field: headache, value: "true", date: date))
                    // Migraine more likely with hormonal headaches
                    let migraineChance = hormoneHit ? 0.35 : 0.15
                    if rng.nextDouble() < migraineChance {
                        bgContext.insert(makeEntry(field: migraine, value: "true", date: date))
                    }
                }

                // Water intake
                let baseWater = didExercise ? 8.0 : 6.0
                let glasses   = clamp(Int((baseWater + rng.nextGaussian(sigma: 1.5)).rounded()), 1, 12)
                bgContext.insert(makeEntry(field: water, value: String(glasses), date: date))

                // Period
                if isPeriod {
                    bgContext.insert(makeEntry(field: period, value: "true", date: date))
                    // Cramps — heaviest days 1-2
                    if case .period(let day) = phase {
                        let baseCramps = day <= 2 ? 7.0 : 4.0
                        let crampScore = clamp(Int((baseCramps + rng.nextGaussian(sigma: 1.5)).rounded()), 1, 10)
                        bgContext.insert(makeEntry(field: cramps, value: String(crampScore), date: date))
                    }
                }

                // PMS
                if isPMS {
                    bgContext.insert(makeEntry(field: pms, value: "true", date: date))
                }

                // Save in batches of 50 days to keep memory low
                if i % 50 == 0 {
                    try? bgContext.save()
                    let p = Double(i + 1) / Double(totalDays)
                    await MainActor.run { progress = p }
                }
            }

            try? bgContext.save()

            await MainActor.run {
                isGenerating = false
                isDone       = true
                progress     = 1.0
            }
        }.value
    }

    // MARK: - Helpers

    private func makeEntry(field: TrackerField, value: String, date: Date) -> LogEntry {
        let secondsOffset = Int.random(in: 25200...79200) // 7am–10pm
        let entryDate     = date.addingTimeInterval(TimeInterval(secondsOffset))
        return LogEntry(date: entryDate, fieldID: field.id, fieldName: field.name, value: value, isAllDay: false)
    }

    private func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int {
        Swift.max(lo, Swift.min(hi, v))
    }

    private func clearAll() {
        fields.forEach  { modelContext.delete($0) }
        entries.forEach { modelContext.delete($0) }
        try? modelContext.save()
    }
}

// MARK: - Cycle Phase

enum CyclePhase: Equatable {
    case period(day: Int)
    case pms
    case ovulation
    case follicular

    var isPeriod: Bool {
        if case .period = self { return true }
        return false
    }
}

// MARK: - Seeded Random (reproducible results)

struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }

    mutating func nextDouble() -> Double {
        Double(nextUInt64() >> 11) / Double(1 << 53)
    }

    mutating func nextGaussian(sigma: Double = 1.0) -> Double {
        let u1 = max(nextDouble(), 1e-10)
        let u2 = nextDouble()
        return sqrt(-2.0 * log(u1)) * cos(2.0 * .pi * u2) * sigma
    }
}
