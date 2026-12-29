import SwiftUI

private let privacyPolicyURL = URL(string: "https://github.com/oomaguma/oneMoreFloor-ios/blob/main/PRIVACY_POLICY.md")!

// Where the combat sounds came from, and the license that lets us use them.
// CC BY 4.0 asks for both links, so they travel with the credit below.
private let pixelCombatURL = URL(string: "https://heltonyan.itch.io/pixelcombat")!
private let ccBy4URL       = URL(string: "https://creativecommons.org/licenses/by/4.0/")!

extension Notification.Name {
    /// The player confirmed ERASE PROGRESS. ContentView does the erasing,
    /// because it owns the running game.
    static let eraseProgress = Notification.Name("com.oneMoreFloor.eraseProgress")
}

// MARK: - Settings View

/// Preferences, Game Center, legal, and credits. Styled like the rest of the
/// game (display-font title, `.gamePanel` cards, palette colors) instead of a
/// stock iOS settings list, so opening it doesn't feel like leaving the game.
struct SettingsView: View {
    @AppStorage("com.oneMoreFloor.soundEnabled")         private var soundEnabled         = true
    @AppStorage(MusicPlayer.enabledKey)                   private var musicEnabled         = true
    @AppStorage("com.oneMoreFloor.hapticsEnabled")       private var hapticsEnabled       = true
    @AppStorage("com.oneMoreFloor.notificationsEnabled") private var notificationsEnabled = true
    @AppStorage(AwayReminders.optedInKey)                private var remindersOptedIn     = false
    @AppStorage("com.oneMoreFloor.autoEquipEnabled")     private var autoEquipEnabled     = true

    @State private var gcManager = GameCenterManager.shared
    @State private var showEraseConfirm = false
    @State private var adChoicesFailed = false
    /// iOS itself is blocking notifications, so our switch can't turn on.
    @State private var showBlockedByIOS = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Title, matching the Codex and the other sheets.
                Text("SETTINGS")
                    .font(Theme.Fonts.display(26))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 20)

                // MARK: Preferences
                sectionHeader("PREFERENCES")
                VStack(spacing: 0) {
                    toggleRow(icon: "speaker.wave.2.fill", iconColor: Theme.Palette.frost,
                              title: "Sound Effects", isOn: $soundEnabled)
                    rowDivider()
                    toggleRow(icon: "music.note", iconColor: Theme.Palette.gold,
                              title: "Music", isOn: $musicEnabled)
                        // A run may be waiting behind this screen, so don't make
                        // the player leave Settings to hear the difference.
                        .onChange(of: musicEnabled) { MusicPlayer.shared.switchFlipped() }
                    rowDivider()
                    toggleRow(icon: "iphone.radiowaves.left.and.right", iconColor: Theme.Palette.shard,
                              title: "Vibration", isOn: $hapticsEnabled)
                    rowDivider()
                    toggleRow(icon: "bell.fill", iconColor: Theme.Palette.flame,
                              title: "Notifications", isOn: $notificationsEnabled)
                    rowDivider()
                    // The off switch for the "come back" kind only, so a player
                    // can drop those and still hear when their hero falls.
                    toggleRow(icon: "shippingbox.fill", iconColor: Theme.Palette.gold,
                              title: "Crate & Return Reminders", isOn: remindersSwitch)
                        .disabled(!notificationsEnabled)
                        .opacity(notificationsEnabled ? 1 : 0.45)
                        .alert("Notifications are blocked", isPresented: $showBlockedByIOS) {
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            Button("Not Now", role: .cancel) { }
                        } message: {
                            Text("Your iPhone isn't letting One More Floor send notifications. You can allow them in the Settings app.")
                        }
                    rowDivider()
                    toggleRow(icon: "shield.lefthalf.filled", iconColor: Theme.Palette.life,
                              title: "Auto-Equip Better Gear", isOn: $autoEquipEnabled)
                }
                .gamePanel(cornerRadius: 14)

                // MARK: Game Center
                sectionHeader("GAME CENTER")
                Button { gcManager.showDashboard() } label: {
                    HStack(spacing: 14) {
                        rowIcon("gamecontroller.fill", color: Theme.Palette.frost)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Leaderboards & Achievements")
                                .font(Theme.Fonts.label(14))
                                .foregroundStyle(gcManager.isAuthenticated ? Theme.Palette.parchment : Theme.Palette.ash)
                            if !gcManager.isAuthenticated {
                                Text("Sign in to Game Center to enable")
                                    .font(Theme.Fonts.body(11))
                                    .foregroundStyle(Theme.Palette.ash)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.Palette.ash)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .gamePanel(cornerRadius: 14)
                }
                .buttonStyle(.plain)
                .disabled(!gcManager.isAuthenticated)

                // MARK: Legal
                sectionHeader("LEGAL")
                linkRow(icon: "hand.raised.fill", iconColor: Theme.Palette.life,
                        title: "Privacy Policy", url: privacyPolicyURL)
                // Only where Google says it's required: mainly Europe.
                if AdManager.offersPrivacyChoices { adChoicesRow() }

                // MARK: Credits
                sectionHeader("CREDITS")
                VStack(spacing: 0) {
                    creditRow(label: "Character & Enemy Art", value: "Zerie")
                    rowDivider()
                    creditRow(label: "Sound Effects", value: "Chequered Ink")
                    rowDivider()
                    // The one credit here with real homework attached: see below.
                    combatSoundsCreditRow()
                    rowDivider()
                    // CC0, so credit isn't required, but it's good manners.
                    creditRow(label: "Interface Sounds", value: "ObsydianX")
                    rowDivider()
                    // SIL Open Font License; the license text ships in the bundle
                    // (Theme/Fonts/Jersey10-OFL.txt).
                    creditRow(label: "Pixel Font", value: "Jersey 10 (OFL)")
                    rowDivider()
                    adCreditRow()
                }
                .gamePanel(cornerRadius: 14)

                // MARK: Erase
                // Down at the bottom, and behind a question, on purpose.
                sectionHeader("DANGER")
                Button { showEraseConfirm = true } label: {
                    HStack(spacing: 14) {
                        rowIcon("trash.fill", color: Theme.Palette.blood)
                        Text("Erase Progress")
                            .font(Theme.Fonts.label(14))
                            .foregroundStyle(Theme.Palette.blood)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .gamePanel(cornerRadius: 14)
                }
                .buttonStyle(.plain)
                .alert("Erase your progress?", isPresented: $showEraseConfirm) {
                    Button("Erase", role: .destructive) {
                        NotificationCenter.default.post(name: .eraseProgress, object: nil)
                    }
                    Button("Cancel", role: .cancel) { }
                } message: {
                    Text("Your run, gold, soul shards, upgrades, legacy bonuses and gear will be gone for good. Finished journeys, the codex and the Hall of the Fallen stay.")
                }

                // MARK: Version footer
                VStack(spacing: 3) {
                    Text("ONE MORE FLOOR")
                        .font(Theme.Fonts.display(13))
                        .tracking(2)
                        .foregroundStyle(Theme.Palette.flame.opacity(0.7))
                    Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                        .font(Theme.Fonts.body(11))
                        .foregroundStyle(Theme.Palette.ash)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background(Theme.Palette.abyss.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    // MARK: - Reminders switch

    /// Off is instant. On has to check with iOS first, which may bring up its
    /// one-time dialog, so the switch only stays on if iOS agrees.
    private var remindersSwitch: Binding<Bool> {
        Binding(
            get: { remindersOptedIn && notificationsEnabled },
            set: { wantsOn in
                guard wantsOn else { remindersOptedIn = false; return }
                Task {
                    let isOn = await NotificationManager.shared.turnOnReminders()
                    if !isOn { showBlockedByIOS = true }
                }
            }
        )
    }

    // MARK: - Reusable components

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(Theme.Fonts.label(12))
            .tracking(2)
            .foregroundStyle(Theme.Palette.dust)
            .padding(.bottom, -10)
    }

    /// The colored icon at the start of each row, in a small tinted tile.
    private func rowIcon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.15)))
    }

    private func rowDivider() -> some View {
        Rectangle()
            .fill(Theme.Palette.stoneEdge.opacity(0.4))
            .frame(height: 1)
            .padding(.leading, 60)
    }

    private func toggleRow(icon: String, iconColor: Color, title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            rowIcon(icon, color: iconColor)
            Text(title)
                .font(Theme.Fonts.label(14))
                .foregroundStyle(Theme.Palette.parchment)
            Spacer()
            Toggle("", isOn: isOn)
                .tint(Theme.Palette.gold)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func linkRow(icon: String, iconColor: Color, title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 14) {
                rowIcon(icon, color: iconColor)
                Text(title)
                    .font(Theme.Fonts.label(14))
                    .foregroundStyle(Theme.Palette.parchment)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.Palette.ash)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .gamePanel(cornerRadius: 14)
        }
    }

    /// Reopens Google's consent form, so players can change what they said about ads.
    private func adChoicesRow() -> some View {
        Button {
            Task { adChoicesFailed = await !AdManager.shared.showPrivacyChoices() }
        } label: {
            HStack(spacing: 14) {
                rowIcon("slider.horizontal.3", color: Theme.Palette.frost)
                Text("Ad Privacy Choices")
                    .font(Theme.Fonts.label(14))
                    .foregroundStyle(Theme.Palette.parchment)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.Palette.ash)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .gamePanel(cornerRadius: 14)
        }
        .buttonStyle(.plain)
        .alert("Couldn't open your ad choices", isPresented: $adChoicesFailed) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func creditRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.dust)
            Spacer()
            Text(value)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.parchment)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    /// Credit for the `hy_*` sounds, from the Pixel Combat pack.
    ///
    /// The pack is free even in a commercial game, but its license (CC BY 4.0)
    /// has conditions: name the creators, link to the source and the license,
    /// and say if the work was changed. Ours was: `Tools/process_sounds.py`
    /// trims, levels and converts every file. So a bare name isn't enough, and
    /// this row has to stay for as long as any `hy_*` file ships.
    private func combatSoundsCreditRow() -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Combat Sounds")
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.dust)
            Text("\"Pixel Combat\" by Helton Yan, with Beto Bezerra. Licensed under CC BY 4.0. Sounds edited for this game.")
                .font(Theme.Fonts.body(11))
                .foregroundStyle(Theme.Palette.parchment)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 24) {
                creditLink("Sound Pack", url: pixelCombatURL)
                creditLink("License", url: ccBy4URL)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 13)
        // The links bring their own height, so the bottom needs less padding.
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A small text link inside a credit. The words are small, but the area
    /// that answers a tap is a full 44 points tall, so thumbs don't miss.
    private func creditLink(_ title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 5) {
                Text(title)
                    .font(Theme.Fonts.label(12))
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(Theme.Palette.frost)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }

    private func adCreditRow() -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Advertising")
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.dust)
            Text("Google AdMob + UMP. Ads respect your ATT preference.")
                .font(Theme.Fonts.body(11))
                .foregroundStyle(Theme.Palette.ash)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
