import SwiftUI

@main
struct ElvishStudyApp: App {
    var body: some Scene {
        WindowGroup("Elvish Study") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Elvish Study")
                    .font(.largeTitle)
                Text("Quenya and Sindarin")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            .padding(40)
            .frame(minWidth: 480, minHeight: 300)
        }
    }
}
