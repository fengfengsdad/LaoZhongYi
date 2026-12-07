import SwiftData
import SwiftUI

struct ContentView: View {
    @AppStorage("auralife.onboarding.completed") private var hasCompletedOnboarding: Bool = false
    @AppStorage("auralife.onboarding.migrated_existing") private var hasMigratedExistingUser: Bool = false
    @Query private var profiles: [UserConstitutionProfile]

    @State private var isShowingLaunchSplash: Bool = true
    @State private var isLaunchReadyForReveal: Bool = false

    private var shouldShowBrandWordmarkOnLaunch: Bool {
        hasCompletedOnboarding || !profiles.isEmpty
    }

    var body: some View {
        ZStack {
            AuraFieldPalette.daylightBackground.ignoresSafeArea()

            if hasCompletedOnboarding {
                MainTabView(isHoldingForLaunchSplash: !isLaunchReadyForReveal)
                    .zIndex(0)
                    .transition(.opacity)
            } else {
                OnboardingFlowView {
                    withAnimation(.easeInOut(duration: 0.65)) {
                        hasMigratedExistingUser = true
                        hasCompletedOnboarding = true
                    }
                }
                .zIndex(1)
                .transition(.opacity)
            }

            if isShowingLaunchSplash {
                FairLaunchSplashView(
                    showWordmark: shouldShowBrandWordmarkOnLaunch,
                    onBeginReveal: {
                        isLaunchReadyForReveal = true
                    },
                    onFinished: {
                        isShowingLaunchSplash = false
                    }
                )
                .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.65), value: hasCompletedOnboarding)
        .task {
            if !hasMigratedExistingUser {
                hasMigratedExistingUser = true
                if !profiles.isEmpty {
                    hasCompletedOnboarding = true
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(PreviewSupport.makeContainer())
}
