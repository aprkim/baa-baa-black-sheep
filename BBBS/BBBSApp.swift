import SwiftUI

@main
struct BBBSApp: App {
    var body: some Scene {
        WindowGroup {
            if AppConfig.useRealtimeVoice {
                RealtimeTestView()
            } else {
                SpeechTestView()
            }
        }
    }
}
