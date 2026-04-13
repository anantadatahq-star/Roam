import SwiftUI

@MainActor
struct GroupsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var store = GroupStore.shared
    @State private var showingCreate = false
    @State private var selectedGroup: RoamGroup?

    var body: some View {
        ZStack {
            theme.colors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                if store.groups.isEmpty {
                    Spacer()
                    emptyState
                    Spacer()
                } else {
                    ScrollView {
                        VStack(spacing: theme.spacing.sm) {
                            ForEach(store.groups) { group in
                                Button { selectedGroup = group } label: {
                                    groupRow(group)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, theme.spacing.md)
                        .padding(.top, theme.spacing.md)
                        .padding(.bottom, 80)
                    }
                }
            }
        }
        .sheet(isPresented: $showingCreate) {
            CreateGroupView()
                .environment(\.theme, theme)
        }
        .sheet(item: $selectedGroup) { group in
            GroupDetailView(group: group)
                .environment(\.theme, theme)
        }
    }

    // MARK: - Views

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.colors.primary)
                    .frame(width: 36, height: 36)
                    .background(theme.colors.surfaceSecondary)
                    .clipShape(Circle())
            }
            Text("Groups")
                .font(.system(size: 22, weight: .bold, design: .serif))
                .foregroundStyle(theme.colors.textPrimary)
            Spacer()
            Button {
                showingCreate = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.colors.primary)
                    .frame(width: 36, height: 36)
                    .background(theme.colors.surfaceSecondary)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, theme.spacing.md)
        .padding(.vertical, theme.spacing.md)
    }

    private var emptyState: some View {
        VStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.1))
                    .frame(width: 90, height: 90)
                Image(systemName: "person.2.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(theme.colors.primary)
            }
            Text("No groups yet")
                .font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundStyle(theme.colors.textPrimary)

            Text("Walk with a friend. Share the map.")
                .font(.system(size: 14))
                .foregroundStyle(theme.colors.textSecondary)

            Button {
                showingCreate = true
            } label: {
                Text("Create a group")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, theme.spacing.lg)
                    .padding(.vertical, 14)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [theme.colors.primaryLight, theme.colors.primary],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
            }
            .padding(.top, theme.spacing.md)
        }
    }

    private func groupRow(_ group: RoamGroup) -> some View {
        HStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: "person.2.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(theme.colors.primary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
                Text("\(group.memberCount) member\(group.memberCount == 1 ? "" : "s")")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.textTertiary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.colors.textTertiary)
        }
        .padding(theme.spacing.md)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
        )
    }
}

// MARK: - Create Group

@MainActor
struct CreateGroupView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var description: String = ""

    var body: some View {
        ZStack {
            theme.colors.background.ignoresSafeArea()

            VStack(spacing: theme.spacing.md) {
                HStack {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(theme.colors.textSecondary)
                    Spacer()
                    Text("New Group")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.colors.textPrimary)
                    Spacer()
                    Button("Create") {
                        guard !name.isEmpty else { return }
                        _ = GroupStore.shared.createGroup(
                            name: name,
                            description: description.isEmpty ? nil : description
                        )
                        dismiss()
                    }
                    .foregroundStyle(name.isEmpty ? theme.colors.textTertiary : theme.colors.primary)
                    .fontWeight(.semibold)
                    .disabled(name.isEmpty)
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.top, theme.spacing.md)

                VStack(alignment: .leading, spacing: theme.spacing.sm) {
                    labeledField("NAME") {
                        TextField("e.g. Weekend walkers", text: $name)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16))
                            .foregroundStyle(theme.colors.textPrimary)
                    }
                    labeledField("DESCRIPTION (OPTIONAL)") {
                        TextField("What's this group about?", text: $description)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16))
                            .foregroundStyle(theme.colors.textPrimary)
                    }
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.top, theme.spacing.lg)

                Spacer()
            }
        }
    }

    private func labeledField<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .tracking(1.2)
                .foregroundStyle(theme.colors.textTertiary)
            content()
                .padding(.horizontal, theme.spacing.md)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: theme.radius.medium)
                        .fill(theme.colors.surface)
                )
        }
    }
}

// MARK: - Group Detail

@MainActor
struct GroupDetailView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var store = GroupStore.shared
    @State private var inviteUsername: String = ""
    @State private var showingInvite = false
    let group: RoamGroup

    private var currentGroup: RoamGroup {
        store.groups.first(where: { $0.id == group.id }) ?? group
    }

    var body: some View {
        ZStack {
            theme.colors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Button("Close") { dismiss() }
                        .foregroundStyle(theme.colors.textSecondary)
                    Spacer()
                    Button {
                        showingInvite = true
                    } label: {
                        Image(systemName: "person.badge.plus")
                            .foregroundStyle(theme.colors.primary)
                    }
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.top, theme.spacing.md)

                ScrollView {
                    VStack(spacing: theme.spacing.lg) {
                        // Group name
                        VStack(spacing: 6) {
                            Text(currentGroup.name)
                                .font(.system(size: 32, weight: .bold, design: .serif))
                                .foregroundStyle(theme.colors.textPrimary)
                            if let desc = currentGroup.description {
                                Text(desc)
                                    .font(.system(size: 14))
                                    .foregroundStyle(theme.colors.textSecondary)
                            }
                        }
                        .padding(.top, theme.spacing.lg)

                        // Members
                        VStack(alignment: .leading, spacing: 8) {
                            Text("MEMBERS")
                                .font(.system(size: 10, weight: .medium))
                                .tracking(1.2)
                                .foregroundStyle(theme.colors.textTertiary)
                                .padding(.leading, 4)

                            VStack(spacing: 0) {
                                ForEach(currentGroup.members) { member in
                                    memberRow(member)
                                    if member.id != currentGroup.members.last?.id {
                                        Divider().overlay(theme.colors.surfaceSecondary)
                                    }
                                }
                            }
                            .background(
                                RoundedRectangle(cornerRadius: theme.radius.large)
                                    .fill(theme.colors.surface)
                            )
                        }
                        .padding(.horizontal, theme.spacing.md)
                    }
                    .padding(.bottom, theme.spacing.xl)
                }
            }
        }
        .alert("Invite by username", isPresented: $showingInvite) {
            TextField("username", text: $inviteUsername)
                .textInputAutocapitalization(.never)
            Button("Invite") {
                guard !inviteUsername.isEmpty else { return }
                store.invite(username: inviteUsername, to: group.id)
                inviteUsername = ""
            }
            Button("Cancel", role: .cancel) { inviteUsername = "" }
        }
    }

    private func memberRow(_ member: GroupMember) -> some View {
        HStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.15))
                    .frame(width: 40, height: 40)
                Text(String(member.username.prefix(1)).uppercased())
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundStyle(theme.colors.primary)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(member.displayName ?? member.username)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.colors.textPrimary)
                    if member.role == .owner {
                        Text("OWNER")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(theme.colors.primary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(theme.colors.primary.opacity(0.15))
                            .clipShape(Capsule())
                    }
                }
                Text("\(member.tilesCleared) tiles")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.textTertiary)
            }
            Spacer()
        }
        .padding(.horizontal, theme.spacing.md)
        .padding(.vertical, 12)
    }
}

#Preview {
    GroupsView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
