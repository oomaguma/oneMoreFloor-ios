#!/usr/bin/env python3
"""
first_run_sim.py: a Monte Carlo of a brand-new player's FIRST run.

Why this exists
---------------
Retention is decided in the first few minutes, and the first real wall in a
fresh run is the floor-10 boss. This script answers "how often does a brand-new
Soldier get past it?" under different first-session designs, so the tuning in
the retention pass (tutorial drop, upgrade hint, first-boss grace, low-HP REST
hint) is chosen with numbers instead of guesses.

It mirrors the live, turn-based combat in DungeonGame.swift:
  * each tap = one hero strike (crit = 2x), then the enemy takes its turn
  * an enemy turn is either a normal hit (max(1, atk - def)) or, 18% of the
    time (35% for bosses), a telegraphed heavy (2x) the player can dodge
  * enemies scale as hpBase + floor * hpPerFloor (CharacterClass.swift), bosses
    get x2.5 HP / x1.5 ATK, the Entrance pool is Slime /
    Werewolf / Werebear / Sporecap, with the Elder Treant as its boss
  * gold per kill = (floor + rand(1...3)) * greed, greed +0.1 per floor
  * Sharpen Blade / Forge Armor cost baseCost * (level + 1)^2 and add +1 each

It is deliberately simplified (no floor events, no random normal-floor drops,
the Soldier's Power Strike approximated as 3 extra strikes every ~24 turns).
Compare scenarios against each other; don't read the absolute numbers as gospel.

Run:  python3 Tools/first_run_sim.py
"""

import random

# MARK: - Game constants (mirror DungeonGame.swift / CharacterClass.swift)

HERO_HP, HERO_ATK, HERO_DEF, HERO_CRIT = 120, 9, 1, 0.10   # Soldier
SLIME    = dict(hp_base=5, hp_per=3, atk_base=1, atk_per=1)
WEREWOLF = dict(hp_base=6, hp_per=4, atk_base=2, atk_per=1)
WEREBEAR = dict(hp_base=7, hp_per=4, atk_base=1, atk_per=1)
SPORECAP = dict(hp_base=6, hp_per=3, atk_base=2, atk_per=1)
TREANT   = dict(hp_base=7, hp_per=4, atk_base=2, atk_per=1)   # the boss
BOSS_HP_MULT, BOSS_ATK_MULT = 2.5, 1.5
HEAVY_NORMAL, HEAVY_BOSS, HEAVY_MULT = 0.18, 0.35, 2.0
ABILITY_EVERY_TURNS, ABILITY_HITS = 24, 3     # Power Strike: 12s cooldown at ~2 taps/s
ENRAGE_AT, ENRAGE_MULT = 0.40, 1.5            # Entrance boss gimmick (BossGimmick.enrage)
DODGE_RATE = 0.7                              # how often a new player picks DODGE
FIRST_CAMP_FLOOR = 5
TRIALS = 20_000


def enemy_stats(floor, boss, boss_hp_scale=1.0):
    """HP / ATK of the enemy on a floor, matching EnemyType.scaledHp/scaledAtk."""
    e = TREANT if boss else random.choice([SLIME, WEREWOLF, WEREBEAR, SPORECAP])
    hp  = max(1, e["hp_base"]  + floor * e["hp_per"])
    atk = max(1, e["atk_base"] + floor * e["atk_per"])
    if boss:
        hp  = int(hp * BOSS_HP_MULT * boss_hp_scale)
        atk = int(atk * BOSS_ATK_MULT)
    return hp, atk


def tutorial_drop(rare_weapon):
    """(atk, def, hp) bonus from the floor-3 tutorial drop."""
    floor_scale = 1.0 + 3 * 0.02
    if rare_weapon:
        base = random.choice([2, 3, 2, 2, 3])          # weapon templates' baseAtk
        return max(1, int(base * floor_scale * 3.2)), 0, 0
    # Today: a random slot, boss-tier rarity at floor 3 (~2/3 Uncommon, ~1/3 Rare).
    mult = floor_scale * (1.8 if random.random() < 49 / 75 else 3.2)
    slot = random.choice(["weapon", "armor", "ring"])
    if slot == "weapon":
        return max(1, int(random.choice([2, 3, 2, 2, 3]) * mult)), 0, 0
    if slot == "armor":
        return 0, max(1, int(random.choice([2, 3, 2]) * mult)), 0
    return 0, 0, max(5, int(random.choice([15, 20]) * mult))


def buy_upgrades(gold):
    """Spend banked gold the way a player following the hint would: cheapest first.
    Returns (atk_bonus, def_bonus)."""
    lv = {"atk": 0, "def": 0}
    base = {"atk": 3, "def": 4}
    while True:
        costs = {k: base[k] * (lv[k] + 1) ** 2 for k in lv}
        k = min(costs, key=costs.get)
        if costs[k] > gold:
            return lv["atk"], lv["def"]
        gold -= costs[k]
        lv[k] += 1


def run(rare_weapon=False, upgrades=False, heavies_in_tutorial=True,
        boss_hp_scale=1.0, rest_when_low=False, boss_enrage=True):
    """One fresh first run. Returns the floor the hero died on, or 11 if the
    floor-10 boss fell."""
    atk, df, max_hp = HERO_ATK, HERO_DEF, HERO_HP
    hp, greed, pot, turns = max_hp, 1.0, 0, 0

    for floor in range(1, 11):
        if floor == 3:   # the guaranteed tutorial drop
            a, d, h = tutorial_drop(rare_weapon)
            atk, df, max_hp, hp = atk + a, df + d, max_hp + h, hp + h
        if floor == FIRST_CAMP_FLOOR:   # scripted first camp: new players REST
            if upgrades:
                a, d = buy_upgrades(pot)
                atk, df = atk + a, df + d
            hp, greed, pot = max_hp, 1.0, 0

        boss = floor == 10
        e_hp, e_atk = enemy_stats(floor, boss, boss_hp_scale)
        e_max = e_hp
        in_tutorial = floor < FIRST_CAMP_FLOOR
        heavy_chance = HEAVY_BOSS if boss else HEAVY_NORMAL
        if in_tutorial and not heavies_in_tutorial:
            heavy_chance = 0.0

        # The low-HP hint teaches the always-available REST button: a player who
        # learned it rests when hurt, or before walking into the boss.
        if rest_when_low and (hp < max_hp * 0.35 or (boss and hp < max_hp * 0.6)):
            hp, greed, pot = max_hp, 1.0, 0

        while e_hp > 0:
            turns += 1
            hits = 1 + (ABILITY_HITS if turns % ABILITY_EVERY_TURNS == 0 else 0)
            for _ in range(hits):
                e_hp -= atk * 2 if random.random() < HERO_CRIT else atk
            if e_hp <= 0:
                break
            # The Entrance boss's gimmick: Enrage, x1.5 damage below 40% HP.
            enrage = ENRAGE_MULT if boss and boss_enrage and e_hp < e_max * ENRAGE_AT else 1.0
            if random.random() < heavy_chance:
                if random.random() < DODGE_RATE:
                    continue                    # dodged: negated, no damage
                hp -= int(max(1, int(e_atk * HEAVY_MULT) - df) * enrage)
            else:
                hp -= int(max(1, e_atk - df) * enrage)
            if hp <= 0:
                return floor
        pot += int((floor + random.randint(1, 3)) * greed)
        greed += 0.1
    return 11


def report(name, **kw):
    results = [run(**kw) for _ in range(TRIALS)]
    beat = sum(r == 11 for r in results) / TRIALS
    before_boss = sum(r < 10 for r in results) / TRIALS
    print(f"{name:<52} beat boss {beat:6.1%}   died before floor 10 {before_boss:6.1%}")


if __name__ == "__main__":
    random.seed(7)
    print(f"Fresh Soldier, first run, {TRIALS:,} trials each\n")
    report("Today (random tutorial drop, no upgrades)")
    report("+ no heavies during the tutorial", heavies_in_tutorial=False)
    report("+ guaranteed Rare weapon", heavies_in_tutorial=False, rare_weapon=True)
    report("+ spends banked gold at first camp", heavies_in_tutorial=False,
           rare_weapon=True, upgrades=True)
    report("+ low-HP REST hint", heavies_in_tutorial=False, rare_weapon=True,
           upgrades=True, rest_when_low=True)
    for scale in (0.85, 0.75, 0.65):
        report(f"+ first-boss grace (boss HP x{scale})", heavies_in_tutorial=False,
               rare_weapon=True, upgrades=True, rest_when_low=True, boss_hp_scale=scale)
    report("+ first-boss grace (HP x0.85, no enrage)  <- shipped", heavies_in_tutorial=False,
           rare_weapon=True, upgrades=True, rest_when_low=True, boss_hp_scale=0.85,
           boss_enrage=False)
    print()
    report("Rare weapon + REST hint, but skips upgrades", heavies_in_tutorial=False,
           rare_weapon=True, rest_when_low=True)
    report("  ...with the shipped first-boss grace", heavies_in_tutorial=False,
           rare_weapon=True, rest_when_low=True, boss_hp_scale=0.85, boss_enrage=False)
