import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
            CalendarView()
                .tabItem { Label("Calendar", systemImage: "calendar") }
            TrendsView()
                .tabItem { Label("Trends", systemImage: "chart.line.uptrend.xyaxis") }
            InsightsView()
                .tabItem { Label("Insights", systemImage: "brain.head.profile") }
            FieldsView()
                .tabItem { Label("Fields", systemImage: "list.bullet") }
        }
    }
}
