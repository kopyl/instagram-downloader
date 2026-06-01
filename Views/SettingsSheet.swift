import SwiftUI

struct SettingsSheet: View {
    @Binding var isPresented: Bool

    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Rendering") {
                    RenderingSettingsView()
                }
                NavigationLink("Telegram forwarding") {
                    TelegramForwardingView()
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        isPresented = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct RenderingSettingsView: View {
    @AppStorage(commentVerticalPaddingKey, store: UserDefaults(suiteName: Names.APPGROUP))
    private var verticalPadding: Double = defaultCommentVerticalPadding

    var body: some View {
        Form {
            Section(
                header: Text("Vertical padding"),
                footer: Text("Space above and below the comment, applied both in the app and in saved snapshots.")
            ) {
                HStack {
                    TextField("Vertical padding", value: $verticalPadding, format: .number)
                        .keyboardType(.decimalPad)
                    Text("pt")
                        .foregroundStyle(.secondary)
                    Stepper("", value: $verticalPadding, in: 0...1000, step: 1)
                        .labelsHidden()
                }
            }
            Section {
                Button("Restore defaults (\(Int(defaultCommentVerticalPadding))pt)") {
                    verticalPadding = defaultCommentVerticalPadding
                }
            }
        }
        .navigationTitle("Rendering")
        .navigationBarTitleDisplayMode(.inline)
    }
}
