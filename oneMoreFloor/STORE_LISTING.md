# One More Floor — App Store Listing (draft)

Draft ASO copy for the overhaul relaunch. These are first-principles drafts — refine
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
> How deep do you dare? Tap to fight, hoard greed for richer loot — then bank it before you fall. New: turn-based combat, class abilities, and boss fights.

## Keywords (≤100 chars, comma-separated, NO spaces)
Don't repeat words already in the name/subtitle (they're indexed automatically).
```
idle,rpg,roguelike,roguelite,crawler,clicker,tap,prestige,offline,pixel,retro,autobattler,loot,climb
```
(~99 chars. Iterate with an ASO tool — singular/plural and competitor gaps matter more than guesses.)

## Description

> ⚔️ ONE MORE FLOOR — just one more...
>
> A dungeon-climbing RPG built on one irresistible question: **how greedy do you dare to be?**
>
> Tap to fight your way down. Every floor you clear without resting cranks your GREED — fatter gold, better loot. But everything you earn is AT RISK until you bank it at a camp. Die, and it's gone. Push too far and lose it all… or play it safe and miss the big haul.
>
> Just. One. More. Floor.
>
> ⚔️ ACTIVE COMBAT — Tap to strike, dodge telegraphed heavy attacks, and unleash each hero's signature ability. Or flip on Auto and let it ride.
> 🔥 PUSH YOUR LUCK — The deeper you go, the richer the rewards — and the more you stand to lose.
> 🛡️ EIGHT HEROES — From the glass-cannon Wizard to the unkillable Knight Templar, each plays differently. Retire heroes to build a dynasty across runs.
> 👹 BOSS FIGHTS — Bosses enrage at low health, raise shields, and heal. Read them and time your strikes.
> 💎 DEEP LOOT — Five rarities, set bonuses, and gear that scales as you descend.
> 🌙 OFFLINE PROGRESS — Your hero keeps farming while you're away.
> ♾️ PRESTIGE — Reset for permanent power and climb even higher.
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
- **Retake "Raid for Glory"** on both screens: hordes replaced raids (OVERHAUL.md 3n).
- Upload the captioned files in `AppStore/Marketing/iPhone-Duo-inner` and `iPhone-Duo-outer`. The raw captures in
  `AppStore/Screenshots` have a transparency channel, which App Store Connect rejects.
- To change a caption, edit `AppStore/Tools/make-marketing.swift` and run it with the folder name:
  `swift AppStore/Tools/make-marketing.swift iPhone-Duo-inner`
- Never show or suggest folding as part of play. The hinge is not a game mechanic.

## What's New (relaunch release notes)
> The biggest update yet — One More Floor is now an active push-your-luck climber:
> • Tap-to-fight turn-based combat (or Auto-battle to idle)
> • GREED: push deeper for richer loot, but bank your gold before you fall
> • Signature abilities for all 8 heroes
> • Dodge telegraphed heavy attacks
> • Boss fights that enrage, shield, and heal
> • New prestige upgrades tied to the new systems

---

## Notes / open items
- **Icon** is the single biggest install-rate lever and is NOT done here — it needs a designer. Concept to brief: a lone hero at the top of a descending stair/abyss, warm gold against the dark, readable at 1× thumbnail. Avoid text in the icon.
- Localize the name/subtitle/keywords per region later; English first.
- A/B test the icon and the first screenshot in App Store Connect once there's install volume.
