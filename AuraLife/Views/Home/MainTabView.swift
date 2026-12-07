import SwiftData
import SwiftUI

struct MainTabView: View {
    enum Tab: Hashable {
        case today
        case care
        case profile
    }

    @State private var selectedTab: Tab = .today
    @State private var weatherAdaptTriggerID: UUID?

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayTimelineView(
                weatherAdaptTriggerID: weatherAdaptTriggerID,
                onNavigateToCareTab: {
                    selectedTab = .care
                }
            )
            .tabItem {
                Label("此刻", systemImage: "sun.max.fill")
            }
            .tag(Tab.today)

            RegimenProgressView()
                .tabItem {
                    Label("调养", systemImage: "leaf.fill")
                }
                .tag(Tab.care)

            ProfileAndSettingsView(
                onNavigateToTodayAndAdaptWeather: {
                    weatherAdaptTriggerID = UUID()
                    selectedTab = .today
                }
            )
            .tabItem {
                Label("我的", systemImage: "person.crop.circle")
            }
            .tag(Tab.profile)
        }
        .tint(AuraTheme.primaryText.opacity(0.86))
    }
}

#Preview {
    MainTabView()
        .modelContainer(PreviewSupport.makeContainer())
}
