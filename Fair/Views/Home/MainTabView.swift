import SwiftData
import SwiftUI

struct MainTabView: View {
    var isHoldingForLaunchSplash: Bool = false

    enum Tab: Hashable {
        case today
        case care
        case profile
    }

    @State private var selectedTab: Tab = .today

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayTimelineView(
                isHoldingForLaunchSplash: isHoldingForLaunchSplash,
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

            ProfileAndSettingsView()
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
