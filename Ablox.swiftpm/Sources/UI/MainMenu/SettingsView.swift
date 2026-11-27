import SwiftUI
import UniformTypeIdentifiers
import AbloxCore

struct SettingsView: View {
    /// Settings → Sound → Menu sounds (MenuSounds).
    @AppStorage(MenuSounds.enabledKey) private var menuSounds = true
    /// Settings → Network → Rooms over Bluetooth (BluetoothService).
    @AppStorage(BluetoothService.enabledKey) private var bluetoothRooms = false
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var session: SessionCoordinator
    @EnvironmentObject private var store: ProjectStore
    @EnvironmentObject private var saves: GameSaves
    @EnvironmentObject private var updater: AppUpdater
    @Environment(\.screenFit) private var fit

    @State private var deletingSave: GameSaveStore.Summary?
    @State private var confirmingDeleteAll = false
    @State private var backupFile: BackupFile?
    @State private var choosingBackup = false
    @State private var installing: UpdateInstall?
    @State private var sharingSave: SharedFile?
    @State private var choosingSaveFile = false
    @State private var choosingBackupFolder = false
    @State private var moving = false
    @State private var search = ""

    /// The group picked in the side list, kept for next time.
    @AppStorage("ablox.settings.pane") private var paneName = SettingsPane.general.rawValue

    private var pane: Binding<SettingsPane> {
        Binding(get: { SettingsPane(rawValue: paneName) ?? .general },
                set: { paneName = $0.rawValue })
    }

    var body: some View {
        Group {
            if fit.isCompact {
                compactLayout
            } else {
                wideLayout
            }
        }
        .sheet(item: $installing) { install in
            UpdateInstallSheet(updater: updater, backup: install.backup)
        }
    }

    // MARK: Layout

    /// Like a Mac's System Settings: the groups down the side, the picked
    /// group's cards beside them.
    private var wideLayout: some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L("Settings"))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    SettingsSearchField(search: $search)
                    SettingsSidebar(selection: pane, search: $search)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, fit.gutter)
            }
            .frame(width: 250)
            .background(Ablox.Palette.wash)

            ScrollView {
                cards
                    .padding(fit.gutter)
                    .frame(maxWidth: 780, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// On a narrow screen: the groups as chips over the cards.
    private var compactLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L("Settings"))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text(L("Controls, feel, and what Ablox is doing on your network."))
                        .font(.subheadline)
                        .foregroundStyle(Ablox.Palette.inkMuted)
                }
                SettingsSearchField(search: $search)
                SettingsPaneChips(selection: pane, search: $search)
                cards
            }
            .padding(fit.gutter)
            .frame(maxWidth: 780, alignment: .leading)
        }
    }

    /// The picked group's cards, or every card the search finds.
    private var cards: some View {
        let shown = SettingsPane.shown(pane: pane.wrappedValue, search: search)
        return VStack(alignment: .leading, spacing: 24) {
            SettingsPaneHeading(pane: pane.wrappedValue, search: search, count: shown.count)
            ForEach(shown, id: \.self) { item in
                card(item)
            }
        }
    }

    @ViewBuilder private func card(_ item: SettingsCard) -> some View {
        switch item {
        case .language: languageCard
        case .look: LookCard()
        case .updates:
            UpdateSettingsCard(updater: updater) {
                installing = UpdateInstall(backup: saves.makeBackupBeforeUpdate(settings: settings, worlds: store))
            }
        case .family: FamilyCard()
        case .games: gamesCard
        case .soundLibrary: SoundLibraryCard()
        case .myMusic: MyMusicCard()
        case .data: dataCard
        case .storage: StorageCard()
        case .comfort: ComfortCard()
        case .seeingAndHearing: AccessibilityCard()
        case .graphics: graphicsCard
        case .controls: controlsCard
        case .playScreen: PlayScreenOptionsCard()
        case .chat: ChatOptionsCard()
        case .aimingAndSearching: MoreSettingsCard()
        case .controllers: ControllersCard()
        case .movement: movementCard
        case .network: networkCard
        case .problemReports: ProblemReportsCard()
        case .suggestionBox: SuggestionBoxCard()
        case .aiHelper: AIHelperCard()
        case .tips: SettingsHelpCard()
        case .moveSettings: SettingsTransferCard()
        case .about: aboutCard
        }
    }

    // MARK: Language

    /// First card on the screen on purpose: it is the one setting someone who
    /// cannot read the others still has to be able to find.
    private var languageCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 15) {
                SectionHeader(L("Language"), systemImage: "globe")

                Picker(L("Language"), selection: $settings.language) {
                    ForEach(LanguagePreference.allCases) { preference in
                        // Each row is written in the language it selects, so
                        // the Japanese one reads as Japanese even now.
                        Text(preference.displayName).tag(preference)
                    }
                }
                .pickerStyle(.segmented)

                Text(L("Ablox Studio has the same setting."))
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkMuted)

                Divider().background(Ablox.Palette.line)

                // Here, near the top, so it is found by whoever cannot type
                // anything else yet.
                KeyboardSettingToggle()
                    .tint(Ablox.Palette.accent)
            }
        }
    }

    // MARK: Games

    /// Which repository the Games tab reads.
    ///
    /// Here rather than hidden, because a school or a club running its own
    /// list is a reasonable thing to want, and because someone should be able
    /// to see where their iPad is fetching from.
    private var gamesCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 13) {
                SectionHeader(L("Game list"), systemImage: "square.stack.3d.up.fill")

                VStack(alignment: .leading, spacing: 5) {
                    Text(L("Which GitHub repository the Games tab reads."))
                        .font(.caption)
                        .foregroundStyle(Ablox.Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        repositoryField("owner/repo", text: $settings.catalogueRepository)
                        Image(systemName: "arrow.triangle.branch")
                            .font(.caption)
                            .foregroundStyle(Ablox.Palette.inkMuted)
                        repositoryField("main", text: $settings.catalogueBranch)
                            .frame(maxWidth: 170)
                    }
                }

                // Shown rather than enforced by rejecting keystrokes: someone
                // mid-way through typing a valid name has not made a mistake.
                if !CatalogueSource(repository: settings.catalogueRepository
                    .trimmingCharacters(in: .whitespacesAndNewlines)).isValidRepository {
                    Label(L("That is not a repository name. Using the built-in list."), systemImage: "info.circle")
                        .font(.caption2)
                        .foregroundStyle(Ablox.Palette.warning)
                } else if !CatalogueSource.isValidReference(settings.catalogueBranch
                    .trimmingCharacters(in: .whitespacesAndNewlines)) {
                    Label(L("That is not a branch name. Using main."), systemImage: "info.circle")
                        .font(.caption2)
                        .foregroundStyle(Ablox.Palette.warning)
                }

                Text(L("Only worlds are downloaded, and only from this repository. Nothing is uploaded."))
                    .font(.caption2)
                    .foregroundStyle(Ablox.Palette.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func repositoryField(_ placeholder: String, text: Binding<String>) -> some View {
        AbloxTextField(placeholder, text: text)
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .font(.callout.monospaced())
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: Saved data

    /// What games have saved here, and the backup file that moves everything
    /// — avatar, coins, saves, worlds — to another iPad.
    private var dataCard: some View {
        // In pieces, each type-checked on its own: as one expression this
        // card was among the slowest things in the app to compile.
        dataImporters(dataAlerts(dataCardContent.onAppear { saves.reload() }))
    }

    private var dataCardContent: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(L("Saved data"), systemImage: "externaldrive.fill")

                Text(L("Games keep your progress — coins, quests, what you unlocked — on this iPad by themselves, even in a friend's room. It comes back next time you play the same game."))
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)

                savedGamesList

                Divider().background(Ablox.Palette.line)

                backupButtons

                Divider().background(Ablox.Palette.line)

                automaticBackup

                dataFooter
            }
        }
    }

    @ViewBuilder private var savedGamesList: some View {
        if saves.summaries.isEmpty {
            Label(L("No game has saved anything yet."), systemImage: "tray")
                .font(.subheadline)
                .foregroundStyle(Ablox.Palette.inkFaint)
        } else {
            VStack(spacing: 8) {
                ForEach(saves.summaries) { summary in
                    saveRow(summary)
                }
            }
            Button(role: .destructive) { confirmingDeleteAll = true } label: {
                Label(L("Delete all saved games"), systemImage: "trash")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Ablox.Palette.danger)
        }
    }

    @ViewBuilder private var backupButtons: some View {
        Text(L("A backup file holds your avatar, coins, saved games and worlds. Keep it in Files or send it to another iPad, then open it there with “Restore from a backup”."))
            .font(.caption)
            .foregroundStyle(Ablox.Palette.inkMuted)
            .fixedSize(horizontal: false, vertical: true)

        HStack(spacing: 10) {
            Button {
                if let url = saves.makeBackup(settings: settings, worlds: store) { backupFile = BackupFile(url: url) }
            } label: {
                Label(L("Make a backup"), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(NeonButtonStyle(.primary))

            Button { choosingBackup = true } label: {
                Label(L("Restore from a backup"), systemImage: "square.and.arrow.down")
            }
            .buttonStyle(NeonButtonStyle(.secondary))
        }

        HStack(spacing: 10) {
            Button { choosingSaveFile = true } label: {
                Label(L("Add one game's save"), systemImage: "doc.badge.plus")
            }
            .buttonStyle(NeonButtonStyle(.secondary))
            Button { moving = true } label: {
                Label(L("Move to another iPad"), systemImage: "ipad.and.arrow.forward")
            }
            .buttonStyle(NeonButtonStyle(.secondary))
        }
    }

    private var automaticBackup: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Automatic backup"))
                .font(.subheadline.weight(.semibold))
            Text(AutoBackup.folderName(settings: settings).map { L("Once a day, to “{}” in Files.", $0) }
                 ?? L("Choose a folder in Files (iCloud Drive keeps it safe even if this iPad is lost), and a backup is written there once a day."))
                .font(.caption)
                .foregroundStyle(Ablox.Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button { choosingBackupFolder = true } label: {
                    Label(AutoBackup.folderName(settings: settings) == nil ? L("Choose a folder") : L("Change folder"), systemImage: "folder.badge.plus")
                }
                .buttonStyle(NeonButtonStyle(.secondary))
                if settings.memory.autoBackupBookmark != nil {
                    Button {
                        AutoBackup.runIfDue(settings: settings, saves: saves, store: store, force: true)
                    } label: {
                        Label(L("Back up now"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(NeonButtonStyle(.secondary))
                    Button(L("Stop"), role: .destructive) { settings.memory.autoBackupBookmark = nil }
                }
            }
            if let last = settings.memory.lastAutoBackup {
                Text(L("Last backup {}", last.formatted(.relative(presentation: .named))))
                    .font(.caption2)
                    .foregroundStyle(Ablox.Palette.inkFaint)
            }
        }
    }

    @ViewBuilder private var dataFooter: some View {
        if let kept = saves.keptBackupFiles.first {
            Button {
                saves.restoreBackup(from: kept, settings: settings, worlds: store, keptHere: true)
            } label: {
                Label(L("Bring back the backup made before the last update"), systemImage: "clock.arrow.circlepath")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Ablox.Palette.accent)
        }

        if let message = saves.lastMessage {
            Label(message, systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(Ablox.Palette.accent)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func dataAlerts<Content: View>(_ content: Content) -> some View {
        content
            .alert(L("Delete this saved game?"), isPresented: Binding(get: { deletingSave != nil }, set: { if !$0 { deletingSave = nil } })) {
                Button(L("Cancel"), role: .cancel) { deletingSave = nil }
                Button(L("Delete"), role: .destructive) {
                    if let deletingSave { saves.delete(deletingSave) }
                    deletingSave = nil
                }
            } message: {
                Text(L("Your progress in “{}” will start again from nothing.", deletingSave?.worldName ?? ""))
            }
            .alert(L("Delete every saved game?"), isPresented: $confirmingDeleteAll) {
                Button(L("Cancel"), role: .cancel) {}
                Button(L("Delete"), role: .destructive) { saves.deleteAll() }
            } message: {
                Text(L("Every game starts again from nothing. Worlds and coins are not touched."))
            }
            .sheet(item: $backupFile) { file in
                BackupShareSheet(url: file.url)
            }
            .sheet(item: $sharingSave) { file in
                ActivityShareSheet(items: [file.url])
            }
            .sheet(isPresented: $moving) {
                MoveWizardSheet()
                    .environmentObject(settings)
                    .environmentObject(saves)
                    .environmentObject(store)
            }
    }

    private func dataImporters<Content: View>(_ content: Content) -> some View {
        content
            .background(
                // A second file picker needs its own view: one per view.
                Color.clear.fileImporter(isPresented: $choosingSaveFile, allowedContentTypes: [.data, .json]) { result in
                    if case let .success(url) = result {
                        saves.lastMessageOverride(saves.importSave(from: url))
                    }
                }
            )
            .overlay(
                Color.clear.fileImporter(isPresented: $choosingBackupFolder, allowedContentTypes: [.folder]) { result in
                    if case let .success(url) = result {
                        _ = AutoBackup.choose(folder: url, settings: settings)
                        AutoBackup.runIfDue(settings: settings, saves: saves, store: store, force: true)
                    }
                }
                .allowsHitTesting(false)
            )
            .fileImporter(isPresented: $choosingBackup, allowedContentTypes: [.data, .json]) { result in
                if case let .success(url) = result {
                    saves.restoreBackup(from: url, settings: settings, worlds: store)
                }
            }
    }

    private func saveRow(_ summary: GameSaveStore.Summary) -> some View {
        HStack(spacing: 11) {
            Image(systemName: "gamecontroller.fill")
                .font(.footnote)
                .frame(width: 20)
                .foregroundStyle(Ablox.Palette.accent)
            VStack(alignment: .leading, spacing: 1) {
                Text(summary.worldName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Ablox.Palette.ink)
                Text(summary.savedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(Ablox.Palette.inkMuted)
            }
            Spacer()
            Button {
                if let url = saves.exportSave(summary) { sharingSave = SharedFile(url: url) }
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .frame(width: Ablox.Metrics.minimumTapTarget, height: Ablox.Metrics.minimumTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Share this game's save"))
            Button { deletingSave = summary } label: {
                Image(systemName: "trash")
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .frame(width: Ablox.Metrics.minimumTapTarget, height: Ablox.Metrics.minimumTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Delete"))
        }
    }

    // MARK: Graphics

    private var graphicsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 15) {
                SectionHeader(L("Graphics"), systemImage: "sparkles.tv")

                Picker(L("Graphics"), selection: $settings.graphicsQuality) {
                    ForEach(GraphicsQuality.allCases, id: \.self) { quality in
                        Text(quality.displayName).tag(quality)
                    }
                }
                .pickerStyle(.segmented)

                Text(settings.graphicsQuality.detail)
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Toggle(isOn: $settings.showFrameRate) {
                    settingLabel(L("Show frame rate"), L("A small counter at the top of the screen while you play."))
                }
                .tint(Ablox.Palette.accent)

                Toggle(isOn: $settings.preferences.detailedAvatars) {
                    settingLabel(L("Detailed characters"), L("Shoes, hands, a belt and other small parts on everyone. Off keeps the plain block characters."))
                }
                .tint(Ablox.Palette.accent)

                Toggle(isOn: $settings.preferences.patternsOnEveryMaterial) {
                    settingLabel(L("Patterns on every material"), L("Plastic, metal, glass, matte and neon get a pattern too, like wood and brick. From the next game you start; a little more for the iPad to draw."))
                }
                .tint(Ablox.Palette.accent)
            }
        }
    }

    // MARK: Controls

    private var controlsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 17) {
                SectionHeader(L("Controls"), systemImage: "hand.draw.fill")

                Toggle(isOn: $settings.joystickOnRight) {
                    settingLabel(L("Joystick on the right"), L("Swaps the stick and the camera area. For left-handed players."))
                }
                .tint(Ablox.Palette.accent)

                Toggle(isOn: $settings.invertCameraY) {
                    settingLabel(L("Invert camera up/down"), L("Drag down to look up."))
                }
                .tint(Ablox.Palette.accent)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        settingLabel(L("Camera sensitivity"), L("How far the view turns for one swipe."))
                        Spacer()
                        Text(String(format: "%.1f×", settings.cameraSensitivity))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Ablox.Palette.accent)
                    }
                    Slider(value: $settings.cameraSensitivity, in: 0.4...2.5)
                        .tint(Ablox.Palette.accent)
                }

                Toggle(isOn: $settings.soundEnabled) {
                    settingLabel(L("Sound effects"), nil)
                }
                .tint(Ablox.Palette.accent)

                Toggle(isOn: $settings.hapticsEnabled) {
                    settingLabel(L("Haptics"), L("A tap when you collect something or hit a checkpoint."))
                }
                .tint(Ablox.Palette.accent)

                Toggle(isOn: $menuSounds) {
                    settingLabel(L("Menu sounds"), L("A little sound for every button in the menus."))
                }
                .tint(Ablox.Palette.accent)
            }
        }
    }

    // MARK: Movement

    private var movementCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 17) {
                SectionHeader(L("Movement"), systemImage: "figure.run") {
                    Button(L("Reset")) { settings.resetToDefaults() }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.plain)
                        .foregroundStyle(Ablox.Palette.accent)
                }

                slider("Walk speed", value: $settings.movement.walkSpeed, range: 2...10, unit: "m/s")
                slider("Jump height", value: $settings.movement.jumpSpeed, range: 3...11, unit: "m/s")
                slider("Gravity", value: $settings.movement.gravity, range: -40...(-6), unit: "m/s²")

                Text(L("These change how your own avatar feels. The world's own gravity still applies to blocks."))
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func slider(_ title: String, value: Binding<Float>, range: ClosedRange<Float>, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Ablox.Palette.ink)
                Spacer()
                Text(String(format: "%.1f %@", value.wrappedValue, unit))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Ablox.Palette.accent)
            }
            Slider(value: value, in: range).tint(Ablox.Palette.accent)
        }
    }

    // MARK: Network

    private var networkCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 15) {
                SectionHeader(L("Network"), systemImage: "lock.shield.fill")

                infoRow(L("Service"), AbloxProtocol.bonjourServiceType, symbol: "bonjour")
                infoRow(L("Transport"), L("TCP over TLS 1.3, pre-shared key"), symbol: "lock.fill")
                infoRow(L("Discovery"), L("Bonjour, plus direct peer-to-peer"), symbol: "antenna.radiowaves.left.and.right")
                infoRow(L("Protocol version"), String(AbloxProtocol.version), symbol: "number")
                infoRow(L("This iPad"), session.localPeerID.description, symbol: "ipad")

                if BluetoothService.isReady {
                    Toggle(isOn: $bluetoothRooms) {
                        settingLabel(L("Rooms over Bluetooth"),
                                     L("Play with iPads and iPhones right next to you, even with no Wi-Fi. The iPad asks the first time."))
                    }
                    .tint(Ablox.Palette.accent)
                }

                Divider().background(Ablox.Palette.line)

                Text(L("Play traffic never touches a server. Worlds and player positions travel directly between iPads on your local network, encrypted with a key derived from the room code the host shows you. Anyone who knows that code can join and can read that session's traffic, so share it only with the people you want in the world. There are two exceptions, and both only read from public GitHub repositories: the Games tab downloads published worlds, and a world set to get its scripts from GitHub fetches them when you host it. Nothing about you is sent."))
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func infoRow(_ title: String, _ value: String, symbol: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.footnote)
                .frame(width: 20)
                .foregroundStyle(Ablox.Palette.accent)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Ablox.Palette.inkMuted)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium).monospacedDigit())
                .foregroundStyle(Ablox.Palette.ink)
        }
    }

    // MARK: About

    private var aboutCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 11) {
                SectionHeader(L("About"), systemImage: "info.circle.fill")
                Text(L("Ablox is a sandbox you build and play with friends in the same room. Build worlds in Ablox Studio, then host them here."))
                    .font(.subheadline)
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Made with SwiftUI, RealityKit and Network.framework. No third-party code."))
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkFaint)
            }
        }
    }

    private func settingLabel(_ title: String, _ detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Ablox.Palette.ink)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Ablox.Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A backup written and waiting to be shared.
private struct BackupFile: Identifiable {
    let url: URL
    var id: URL { url }
}

private struct BackupShareSheet: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "externaldrive.badge.checkmark")
                .font(.system(size: 44))
                .foregroundStyle(Ablox.Palette.accent)
            Text(verbatim: url.lastPathComponent)
                .font(.headline.monospaced())
                .multilineTextAlignment(.center)
            Text(L("Save it to Files, or AirDrop it to the iPad you are moving to."))
                .font(.subheadline)
                .foregroundStyle(Ablox.Palette.inkMuted)
                .multilineTextAlignment(.center)
            ShareLink(item: url) {
                Label(L("Share or save to Files"), systemImage: "square.and.arrow.up")
                    .frame(maxWidth: 280)
            }
            .buttonStyle(NeonButtonStyle(.primary))
            Button(L("Done")) { dismiss() }
                .buttonStyle(NeonButtonStyle(.secondary))
        }
        .padding(30)
        .presentationDetents([.medium])
    }
}
