import SwiftUI

struct TelegramForwardingSheet: View {
    @Binding var isPresented: Bool
    @AppStorage("telegramForwardingEnabled", store: UserDefaults(suiteName: Names.APPGROUP)) private var telegramForwardingEnabled = false
    @AppStorage("telegramChatID", store: UserDefaults(suiteName: Names.APPGROUP)) private var telegramChatID = ""
    @AppStorage("telegramBotToken", store: UserDefaults(suiteName: Names.APPGROUP)) private var telegramBotToken = ""
    
    var body: some View {
        NavigationView {
            Form {
                Section {
                    Toggle("Enabled", isOn: $telegramForwardingEnabled)
                }
                Section(header: Text("Chat ID")) {
                    TextField("Chat ID", text: $telegramChatID)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                }
                Section(header: Text("Bot Token")) {
                    TextField("Bot Token", text: $telegramBotToken)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            }
            .navigationTitle("Telegram forwarding")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        isPresented = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
