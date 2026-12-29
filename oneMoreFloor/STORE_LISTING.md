# One More Floor — App Store Listing

The copy for 2.1.0 (written 2026-12-29). The name, subtitle and keywords are first-principles drafts — refine
the keyword field against a real ASO tool / competitor scan before submitting. App
Store character limits are noted in parentheses.

The positioning hook the whole listing leans on: **"How greedy do you dare to be?"** —
push-your-luck is the differentiator, so it leads.

---

## App name (≤30 chars)
Adding a genre keyword to the name is worth real ranking, so:
- **Recommended:** `One More Floor: Idle RPG` (24)
- Brand only: `One More Floor` (14)
- Alt: `One More Floor: Dungeon RPG` (27)

## Subtitle (≤30 chars)
Prime keyword real estate — don't waste it on fluff.
- **Recommended:** `Push-your-luck dungeon RPG` (26)
- Alts: `Roguelite idle dungeon dive` (27) · `Tap, climb, bank, repeat` (24)

## Promotional text (≤170 chars — editable anytime, no review)
> New: every hero has an ending. Go 70 floors down, open the last door, then see how deep Endless goes. 24 new monsters, and hordes that won't stop coming.

## Keywords (≤100 chars, comma-separated, NO spaces)
Don't repeat words already in the name/subtitle (they're indexed automatically).
```
idle,rpg,roguelike,roguelite,crawler,clicker,tap,prestige,offline,pixel,retro,autobattler,loot,horde
```
(~99 chars. Iterate with an ASO tool — singular/plural and competitor gaps matter more than guesses.)

## Description

Plain text only: App Store Connect shows `**` as asterisks (2.0.0 went out that way).

> ONE MORE FLOOR — just one more...
>
> A dungeon-diving RPG built on one irresistible question: how greedy do you dare to be?
>
> Tap to fight your way down. Every floor you clear without resting cranks your GREED — fatter gold, better loot. But everything you earn is AT RISK until you bank it at a camp. Die, and it's gone. Push too far and lose it all… or play it safe and miss the big haul.
>
> Just. One. More. Floor.
>
> ACTIVE COMBAT — Tap to strike, dodge telegraphed heavy attacks, and unleash each hero's signature ability. Beat your first boss to unlock Auto, then let it ride.
> PUSH YOUR LUCK — The deeper you go, the richer the rewards — and the more you stand to lose.
> EIGHT HEROES, EIGHT ENDINGS — From the glass-cannon Wizard to the unkillable Knight Templar, each plays differently. Take each one 70 floors down, then open the last door.
> ENDLESS — Finish one journey and the floors stop ending. Bring everything you own and see how deep you get.
> HORDES — When the drums start, hide or stand your ground. The waves keep coming until you leave, or can't.
> BOSS FIGHTS — Seven levels, seven bosses. They enrage at low health, raise shields, and heal. Read them and time your strikes.
> DEEP LOOT — Five rarities, set bonuses, and gear you can see on your hero.
> OFFLINE PROGRESS — Your hero keeps fighting while you're away.
> PRESTIGE — Reset an Endless run for permanent power and dive even deeper.
>
> Free to play. How deep will you get?

## Screenshots (6) — concepts + captions
The captions carry the store page; lead with the hook, not features.
1. Mid-fight, greed meter high, at-risk gold climbing — **"Push deeper. Get greedy."**
2. The rest-site decision card — **"Bank it… or risk it all?"**
3. Boss fight with the ENRAGED badge showing — **"Bosses fight back."**
4. A class ability mid-cast (Wizard Fireball) — **"Eight heroes. Eight playstyles."**
5. Equipment screen with a legendary drop — **"Loot worth the risk."**
6. "While you were away" offline summary — **"Earn even while you sleep."**

### iPhone Duo screenshots
Apple takes a separate set for each of the Duo's screens, up to 10 images each, with no transparency.
Adding them puts a "made for iPhone Duo" badge on the product page. They become required in April 2027
for apps built with the iOS 27.1 SDK or later.
- **Inner screen** (2853 × 2007, unfolded and sideways): the next enemy should lead, because no other iPhone shows it.
  **Retake before uploading:** the current "Keep the Slain" shot shows the bottle that used to stand beside the fight, and the
  other captures have the fight on the right. It's on the left now, with the next enemy on the right.
  Order: Keep the Slain, Line the Shelves, Push Your Luck, Raid for Glory, Grow Stronger, Descend the Dungeon.
- **Outer screen** (1398 × 2034, closed and upright): Battles on Auto, Push Your Luck, Raid for Glory, Hunt for Loot, One More Floor?
- **Retake "Raid for Glory"** on both screens: hordes replaced raids (OVERHAUL.md 3q).
- Upload the captioned files in `AppStore/Marketing/iPhone-Duo-inner` and `iPhone-Duo-outer`. The raw captures in
  `AppStore/Screenshots` have a transparency channel, which App Store Connect rejects.
- To change a caption, edit `AppStore/Tools/make-marketing.swift` and run it with the folder name:
  `swift AppStore/Tools/make-marketing.swift iPhone-Duo-inner`
- Never show or suggest folding as part of play. The hinge is not a game mechanic.

## What's New (2.1.0, ≤4000 chars)

> The dungeon finally has a bottom. Getting there is your problem.
>
> THE LAST FLOOR
> • Every hero is now on a journey: 70 floors, then one more. Someone is waiting there.
> • All 8 heroes have their own ending.
> • Your first ending opens Endless, where the floors never stop and everything you own comes with you.
> • New heroes start a journey with nothing. Your gold, gear and shards wait safely for Endless.
> • Already playing? Your current run carries on where it was, with everything you have. Been past floor 70? Endless is already open.
>
> HORDES REPLACE RAIDS
> • Hear drums? You have two floors to get ready.
> • Hide for free, or stand and fight wave after wave. Leave whenever you like.
> • A horde never touches your gold at risk, and you keep the rewards for every wave you held.
>
> NEW MONSTERS, NEW PLACES
> • 24 new monsters. Every level now has its own enemies and its own boss.
> • The new ones start undiscovered in your bestiary. Go introduce yourself.
> • All seven levels are redrawn, with scenery that moves as you walk and a boss room at the end.
> • Bosses now fall in slow motion. You earned it.
>
> HEROES WORTH LOOKING AT
> • All 8 heroes are redrawn, and the armor and weapon you wear now show.
> • Pick your hero around a campfire, and rest by the fire after a boss.
>
> MUSIC
> • A title theme, a tune for every level, and more for bosses and hordes. Music has its own switch in Settings.
>
> ALSO NEW
> • Made for iPhone Duo, open or closed.
> • Hold an upgrade to keep buying it.
> • Auto now unlocks when you beat your first boss, on floor 10. Already past it? You keep Auto.
> • With Auto on, the big STRIKE button gets out of the way.
> • Open a free supply crate of gold every day. You can watch an ad to double it.
> • Come across a Sealed Chest? Watch an ad for Rare or better loot, or just walk past.
> • Want a nudge? Turn on Crate & Return Reminders in Settings. They're off unless you say yes.
> • Players in Europe can change their ad choices any time in Settings.
> • Shrine prices and rewards now grow with depth.
> • Remove Ads owners: your pot now doubles by itself after every boss.
> • A new title screen that sets up the story, a new app icon and pixel font, and better VoiceOver support.
>
> FIXED
> • Watching an ad could undo a revive or lose a reward.
> • Night Watch could stop early. It now lasts the full 24 hours.
> • Leaving the app after a fall could bank gold you had lost.
>
> Thanks for playing. Just one more floor. Then one more.

---

## Notes / open items
- **Icon** is the single biggest install-rate lever. It's the Knight on the cliff under a huge moon, drawn by `Tools/app_icon/build.py`. App Store Connect takes it from the build, so the new one shows once a version with it is released.
- Localize the name/subtitle/keywords per region later; English first.
- A/B test the icon and the first screenshot in App Store Connect once there's install volume.
