import SwiftUI
import NutriCore
#if canImport(UIKit)
import UIKit
#endif

struct MultiplayerView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedGroupId: String?
    @State private var showJoinCreate = false
    @State private var copiedCode = false

    private var activeGroup: GroupSummary? {
        if let id = selectedGroupId, let found = store.groups.first(where: { $0.id == id }) {
            return found
        }
        return store.groups.first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if store.groups.isEmpty {
                        emptyState
                    } else {
                        groupPickerHeader
                        if let lb = store.selectedGroupLeaderboard {
                            leaderboardCard(lb)
                        } else {
                            ProgressView("Обновляем рейтинг...")
                                .padding()
                        }
                    }
                }
                .padding()
            }
            .background(NutriTheme.groupedBackground)
            .navigationTitle("Друзья")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showJoinCreate = true
                    } label: {
                        Image(systemName: "person.badge.plus")
                    }
                }
            }
            .refreshable {
                await store.refreshAllFromServer()
                if let g = activeGroup {
                    await store.loadLeaderboard(groupId: g.id)
                }
            }
            .task(id: activeGroup?.id) {
                if let g = activeGroup {
                    await store.loadLeaderboard(groupId: g.id)
                }
            }
            .sheet(isPresented: $showJoinCreate) {
                GroupJoinCreateSheet()
                    .environment(store)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.3.sequence.fill")
                .font(.system(size: 48))
                .foregroundStyle(Color.accentColor)
            Text("Соревнуйтесь в точности КБЖУ")
                .font(.title3.bold())
            Text("Создайте приватную группу и отправьте код друзьям. Рейтинг честный: сравнивается процент попадания в вашу личную норму — будь то сушка, поддержание или набор массы.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Создать или войти в группу") {
                showJoinCreate = true
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .nutriCard(padding: 24)
    }

    private var groupPickerHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            if store.groups.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.groups) { group in
                            Button {
                                selectedGroupId = group.id
                            } label: {
                                Text(group.name)
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(activeGroup?.id == group.id ? Color.accentColor : NutriTheme.tertiaryBackground)
                                    .foregroundStyle(activeGroup?.id == group.id ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if let group = activeGroup {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.name)
                            .font(.headline)
                        Text("Участников: \(group.memberCount) · Код: \(group.inviteCode)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = group.inviteCode
                        #endif
                        Haptics.notify(.success)
                        copiedCode = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copiedCode = false
                        }
                    } label: {
                        Label(copiedCode ? "Скопировано" : "Код", systemImage: copiedCode ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .nutriCard()
    }

    private func leaderboardCard(_ leaderboard: GroupLeaderboard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Рейтинг за день (по % соблюдения КБЖУ)")
                .font(.headline)

            ForEach(Array(leaderboard.members.enumerated()), id: \.element.id) { index, member in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Text("#\(index + 1)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(index == 0 ? .orange : .secondary)
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(member.displayName)
                                    .font(.headline)
                                Text(member.goal.shortTitleRu)
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.15))
                                    .foregroundStyle(Color.accentColor)
                                    .clipShape(Capsule())
                            }
                            Text("\(Int(member.caloriesConsumed)) / \(Int(member.caloriesTarget)) ккал · Белок \(Int(member.proteinConsumed))/\(Int(member.proteinTarget))г")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(member.adherenceScore)%")
                                .font(.title3.bold().monospacedDigit())
                                .foregroundStyle(member.adherenceScore >= 80 ? .green : .primary)
                            if member.streakDays > 0 {
                                Text("🔥 \(member.streakDays) дн.")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach(ReactionEmoji.allCases) { emoji in
                            let info = member.reactions.first { $0.emoji == emoji.rawValue }
                            let count = info?.count ?? 0
                            let active = info?.reactedByMe ?? false
                            Button {
                                Task {
                                    await store.toggleReaction(
                                        groupId: leaderboard.group.id,
                                        toUserId: member.userId,
                                        emoji: emoji
                                    )
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(emoji.rawValue)
                                    if count > 0 {
                                        Text("\(count)")
                                            .font(.caption2.bold())
                                    }
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(active ? Color.accentColor.opacity(0.2) : NutriTheme.tertiaryBackground)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                        Text("7д ср: \(member.weeklyAvgScore)%")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .nutriCard(padding: 14)
            }
        }
    }
}
