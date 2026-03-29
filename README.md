# LifeLog — Personal Health & Lifestyle Tracker

A fully customizable iOS health and lifestyle tracking app built with SwiftUI and SwiftData. Track anything that matters to you — symptoms, mood, sleep, exercise, menstrual cycle, work shifts, and more — then uncover patterns and correlations in your data over time.

---

## What Is LifeLog?

LifeLog lets you define your own tracking fields instead of locking you into a fixed set of health metrics. Whether you want to track migraines alongside barometric pressure, monitor how your sleep affects next-day energy, or log shift work schedules, LifeLog adapts to your life.

All data is stored **locally on your device** — no accounts, no cloud sync, no data sharing.

---

## Features

### Custom Tracking Fields
- Create unlimited custom fields with your choice of type: Yes/No toggle, Scale 1–10, Number, Notes, or Work Schedule
- Choose a name, icon, and colour for each field
- Reorder or hide fields at any time
- Each field remembers whether to connect data points on charts

### Health & Wellness Tracking
- **Headaches and migraines** — log onset time, severity, and duration
- **Menstrual cycle** — track period days, cramps, PMS, and cycle length
- **Sleep quality** — rate sleep on a 1–10 scale with timestamps
- **Mood and energy** — daily mood scoring with optional notes
- **Exercise and activity** — log workouts with duration tracking
- **Water intake** — count glasses or ounces throughout the day
- **Medications and supplements** — yes/no daily adherence tracking
- **Symptoms** — any recurring or intermittent symptom you want to monitor
- **Mental health** — anxiety, stress, depression mood journaling
- **Chronic conditions** — IBS, fibromyalgia, chronic fatigue, pain levels

### Work Schedule Tracking
- **Shift work mode** — define named shifts (Day Shift, Night Shift, etc.) with start and end times
- **Overnight shift support** — shifts that cross midnight are correctly handled and displayed
- **Set schedule mode** — fixed hours (e.g. 9–5) with optional auto-population on workdays
- **Custom shift colours** — instantly see your schedule on the Gantt chart

### Time-Aware Logging
- Record the exact **hour and minute** of each entry, not just the date
- **All-day event** option for things that don't have a specific time
- Add **duration** to events (e.g. exercise lasted 45 minutes)
- Log historical entries by tapping any day on the calendar

### Calendar View
- Browse your tracking history day by day
- Add or edit entries for any past date
- See at a glance which fields were logged each day

### Trends & Charts
- **Multi-field charts** — overlay multiple fields on the same graph
- **Time ranges** — 1 week, 1 month, 3 months, 6 months, 1 year, 2 years
- **Gantt chart for work fields** — visualise shift schedules with colour-coded time-of-day bars
- **Overnight shifts** shown correctly split across days
- Per-field setting to connect data points with a line or show as individual dots

### Pattern & Correlation Analysis (Insights)
- **Correlation detection** — automatically finds relationships between any two fields (e.g. poor sleep → low mood next day)
- **Pearson correlation** for numeric pairs
- **Lag correlation** — detects delayed effects up to 7 days (e.g. alcohol → next-day headache)
- **Periodicity / cycle detection** — identifies repeating cycles using autocorrelation and gap analysis
- **Day-of-week patterns** — surfaces fields that cluster on specific days of the week
- **Scatter plots and bar charts** in the correlation detail view

### Data Export
- Export all your data as a **CSV file** via the iOS share sheet
- Compatible with Excel, Numbers, Google Sheets, and any data analysis tool
- No special permissions required

---

## Planned Features

- **Apple Watch integration** — HRV, resting heart rate, sleep stages, SpO₂, steps (requires Apple Developer account)
- **WeatherKit integration** — barometric pressure, temperature, humidity, UV index correlated with your symptoms
- **iCloud sync** — share data across your iPhone, iPad, and Mac
- **Widgets** — quick-log from your home screen

---

## Technical Details

- **Platform:** iOS 17+
- **Language:** Swift 5.9
- **UI Framework:** SwiftUI
- **Persistence:** SwiftData
- **Charts:** Swift Charts (native, no third-party dependencies)
- **Privacy:** All data stored locally using SwiftData; no network requests; no analytics

---

## Screenshots

*Coming soon*

---

## Getting Started (Development)

1. Clone the repository
2. Open `trackerApp.xcodeproj` in Xcode 15 or later
3. Select your simulator or device
4. Press ⌘R to build and run
5. No API keys or configuration required — the app runs fully offline

---

## Privacy

LifeLog stores all data locally on your device using Apple's SwiftData framework. No data is transmitted to any server. No analytics or crash reporting is included. Your health information never leaves your phone.

See [PRIVACY_POLICY.md](PRIVACY_POLICY.md) for the full privacy policy (suitable for App Store submission).

---

## Keyword Index

*For discoverability — these are the use cases this app is designed for:*

health tracker, symptom tracker, period tracker, menstrual cycle app, cycle tracking, ovulation tracking, migraine tracker, headache diary, headache log, mood tracker, mood journal, daily mood log, sleep tracker, sleep quality log, energy tracker, exercise log, workout tracker, chronic illness tracker, chronic pain journal, fibromyalgia tracker, IBS tracker, chronic fatigue tracker, mental health journal, anxiety tracker, stress log, medication tracker, pill reminder log, water intake tracker, hydration log, shift work tracker, night shift log, work schedule tracker, nurse schedule app, rotating shift app, custom health tracker, personalised health log, lifestyle tracker, wellness journal, habit tracker, daily log, self-tracking, quantified self, pattern finder, correlation finder, data insights health, biohacking tracker, iOS health app, SwiftUI health app, offline health tracker, privacy health app, no account health app, local data health app, CSV export health data, calendar health tracker, historical health log, long-term health trends, 2-year health chart, multi-field health chart, health data analysis, health correlation, lag effect health, weekly pattern health, cycle detection health, Apple Watch health sync, HealthKit integration, WeatherKit barometric pressure migraine
