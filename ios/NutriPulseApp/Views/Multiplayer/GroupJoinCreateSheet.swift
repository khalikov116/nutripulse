import SwiftUI
import NutriCore

struct GroupJoinCreateSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var mode = 0
    @State private var groupName = ""
    @State private var inviteCode = ""
    @State private var isSubmitting = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Действие", selection: $mode) {
                        Text("Создать группу").tag(0)
                        Text("Войти по коду").tag(1)
                    }
                    .pickerStyle(.segmented)
                }

                if mode == 0 {
                    Section("Новая приватная группа") {
                        TextField("Название (например: Зал и кухня)", text: $groupName)
                    }
                } else {
                    Section("Код приглашения от друга") {
                        TextField("Например: X7K9P2", text: $inviteCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                }

                if let errorText {
                    Section {
                        Text(errorText)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Мультиплеер")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(mode == 0 ? "Создать" : "Войти") {
                        Task { await submit() }
                    }
                    .disabled(isSubmitting || (mode == 0 ? groupName.trimmingCharacters(in: .whitespaces).count < 2 : inviteCode.trimmingCharacters(in: .whitespaces).count < 4))
                }
            }
        }
    }

    private func submit() async {
        isSubmitting = true
        errorText = nil
        defer { isSubmitting = false }
        do {
            if mode == 0 {
                try await store.createGroup(name: groupName)
            } else {
                try await store.joinGroup(inviteCode: inviteCode)
            }
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
