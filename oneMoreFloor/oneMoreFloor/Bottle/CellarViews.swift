// CellarViews.swift
// The cellar on screen: shelves of corked bottles, one bottle up close (still
// alive to tilts and taps), and the picture players share. It works on every
// iPhone; only the bottle beside the fight needs a Duo.

import SwiftUI
import UniformTypeIdentifiers

// MARK: - Shelves (Prestige tab, and the CELLAR button beside the bottle)

struct CellarSection: View {
    let cellar: Cellar
    /// How full the bottle in progress is, so there's always something to watch.
    let filling: SlainBottle
    @State private var selected: SealedBottle?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("THE CELLAR")
                    .font(Theme.Fonts.display(18))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow()
                Spacer()
                Text("\(cellar.totalFilled) filled")
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(Theme.Palette.dust)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(filling.isFull ? "Your next kill starts a new bottle."
                                    : "Next bottle: \(filling.enemyIDs.count) of \(SlainBottle.capacity) slain")
                    .font(Theme.Fonts.body(13))
                    .foregroundStyle(Theme.Palette.dust)
                GameBar(fraction: Double(filling.enemyIDs.count) / Double(SlainBottle.capacity),
                        color: Theme.Palette.frost, height: 8, showsGhost: false)
                    .accessibilityHidden(true)   // the line above says the same
            }

            if cellar.bottles.isEmpty {
                Text("Every enemy you slay goes in a bottle. Fill one and it's corked and kept here.")
                    .font(Theme.Fonts.body(13))
                    .foregroundStyle(Theme.Palette.dust)
            } else {
                // Lazy, so sixty bottles only draw as they scroll into view.
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(cellar.bottles) { bottle in
                        Button { selected = bottle } label: { shelfSpot(bottle) }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .ignore)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel("Bottle \(bottle.number), \(bottle.floorsLine), \(bottle.contentsLine)")
                    }
                }
            }
        }
        .padding(14)
        .gamePanel(cornerRadius: 16)
        .sheet(item: $selected) { BottleDetailView(bottle: $0) }
    }

    /// No gap between columns, so the planks join up into one long shelf.
    private func shelfSpot(_ bottle: SealedBottle) -> some View {
        VStack(spacing: 0) {
            StillBottleView(bottle: bottle)
                .padding(.horizontal, 12)
            Rectangle()
                .fill(LinearGradient(colors: [Color(red: 0.45, green: 0.28, blue: 0.16),
                                              Color(red: 0.24, green: 0.14, blue: 0.08)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: 9)
            Text("No. \(bottle.number)")
                .font(Theme.Fonts.label(12))
                .foregroundStyle(Theme.Palette.parchment)
                .padding(.top, 5)
            Text(bottle.floorsLine)
                .font(Theme.Fonts.body(11))
                .foregroundStyle(Theme.Palette.dust)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - The CELLAR button's sheet

struct CellarSheet: View {
    let cellar: Cellar
    let filling: SlainBottle

    var body: some View {
        ScrollView {
            CellarSection(cellar: cellar, filling: filling)
                .padding(16)
                .padding(.top, 14)
        }
        .background(Theme.Palette.abyss)
        .environment(\.colorScheme, .dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationSizing(.form)
    }
}

// MARK: - One bottle

private struct BottleDetailView: View {
    let bottle: SealedBottle

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text("No. \(bottle.number)")
                    .font(Theme.Fonts.display(26))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
                Text("\(bottle.floorsLine) · \(bottle.contentsLine)")
                    .font(Theme.Fonts.label(13))
                    .foregroundStyle(Theme.Palette.dust)
            }
            .padding(.top, 28)

            // Poured fresh each time you take it down off the shelf.
            LiveBottleView(enemyIDs: bottle.enemyIDs, bossSlots: bottle.bossSlots)
                .frame(maxHeight: .infinity)

            Text("Tilt your phone, or tap the glass.")
                .font(Theme.Fonts.body(13))
                .foregroundStyle(Theme.Palette.dust)

            ShareLink(item: BottleCardImage(bottle: bottle),
                      message: Text(verbatim: bottle.shareMessage),
                      preview: SharePreview("Bottle No. \(bottle.number)")) {
                Label("SHARE", systemImage: "square.and.arrow.up")
                    .font(Theme.Fonts.display(17))
                    .foregroundStyle(Color.black.opacity(0.8))
                    .frame(maxWidth: 400)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.Palette.gold))
            }
            // ShareLink has no "did share" callback, so count the tap (the
            // same way FallenShareButton does).
            .simultaneousGesture(TapGesture().onEnded {
                Analytics.bottleShareTapped(deepestFloor: bottle.deepestFloor)
            })
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.abyss)
        .environment(\.colorScheme, .dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationSizing(.form)
    }
}

// MARK: - Sharing

/// The picture. Some apps post only the image and drop the message with its
/// link, so the image itself says what the game is and where to find it.
struct BottleCardView: View {
    let bottle: SealedBottle

    var body: some View {
        VStack(spacing: 10) {
            StillBottleView(bottle: bottle)
                .frame(height: 330)
            Text("No. \(bottle.number)")
                .font(Theme.Fonts.display(24))
                .foregroundStyle(Theme.Palette.parchment)
                .gameShadow(3)
            Text("\(bottle.floorsLine) · \(bottle.contentsLine)")
                .font(Theme.Fonts.label(14))
                .foregroundStyle(Theme.Palette.gold)
            Text("ONE MORE FLOOR")
                .font(Theme.Fonts.display(13))
                .tracking(2)
                .foregroundStyle(Theme.Palette.flame)
                .padding(.top, 6)
            Text("Free on the App Store")
                .font(Theme.Fonts.label(12))
                .foregroundStyle(Theme.Palette.dust)
                .padding(.top, -6)
        }
        .padding(24)
        .frame(width: 320)
        .gamePanel(tint: Theme.Palette.stoneEdge, cornerRadius: 24)
        .padding(16)
        .background(Theme.Palette.abyss)
    }
}

/// Turned into a PNG only when the share sheet asks for it (see FallenCardImage).
private struct BottleCardImage: Transferable {
    let bottle: SealedBottle

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            try await MainActor.run {
                let renderer = ImageRenderer(content: BottleCardView(bottle: card.bottle)
                    .environment(\.colorScheme, .dark))
                renderer.scale = 3
                guard let data = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
                return data
            }
        }
    }
}
