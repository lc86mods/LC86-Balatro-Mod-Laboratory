# LC86 Mod Laboratory
**Version 1.0.0 · LC86 Media · Free unofficial Balatro mod**

Play your way. A sandbox menu, ten animal Jokers, three additional cards and two custom soundtrack tracks. Start normally, create unusual decks or experiment with overpowered combinations.

## Features

- **Press C** to open the LC86 menu. Configure starting money, hands, discards, hand size, slots, shop offers, rewards, economy, blinds and more.
- Select playing cards, editions, enhancements and seals; add copies of Jokers, consumables, packs, vouchers and tags. Actual card art is supplied by your installed game for native content.
- Choose a starting deck, stake or challenge, force a boss, set poker-hand levels and adjust supported numeric card definitions for your next run.
- Change Rare Joker odds and the LC86 soundtrack during play.
- Use normal rules and let LC86 content appear naturally, or make a sandbox run with your own rules.
- Ten original animal Jokers, The Laboratory voucher, Andromeda Planet and The Alchemist Tarot.
- Midnight Menagerie (title) and Cabbage's Casino (gameplay); switch off the soundtrack for normal game music.

### First-time installation — Windows / Steam

**Recommended: mod manager**

Install [r2modman](https://thunderstore.io/c/balatro/p/ebkr/r2modman/) or [Thunderstore Mod Manager](https://thunderstore.io/c/balatro/). Select Balatro, create a profile, install LC86 Mod Laboratory when available, then launch modded from the manager. The Thunderstore package declares Steamodded 26.1002.0, which in turn requires Lovely. Other loader versions and platforms are not certified for this first release.

**Manual installation**

1. Close Balatro. Back up your saves: press **Windows + R**, enter `%AppData%\Balatro`, and copy the folder contents somewhere safe outside the active game folder.
2. Install [Lovely](https://github.com/ethangreen-dev/lovely-injector/releases) using the [official Windows instructions](https://docs.smods.dev/Installation/Installing%20Steamodded%20windows/). Steam's **Manage → Browse local files** opens the game folder; extract the correct Windows injector DLL for the Lovely version you download. The current guide uses `winmm.dll`; older versions used `version.dll`. Do not install both or use unofficial downloads.
3. Install [Steamodded 26.1002.0](https://thunderstore.io/c/balatro/p/Steamodded/Steamodded/v/26.1002.0/), following the official instructions. You need a single Steamodded folder inside `%AppData%\Balatro\Mods`. Start Balatro once and check the Mods button.
4. Close Balatro. Press **Windows + R**, enter `%AppData%\Balatro\Mods`, and press Enter. Create the Mods folder if needed.
5. Extract the manual LC86 ZIP into that folder. There should be one `LC86` folder containing `LC86.json`, `main.lua` and `assets`. If you downloaded the flat Thunderstore ZIP manually instead, create the LC86 folder first and extract the flat package into it.
6. Launch Balatro. Look for LC86 in Mods. Press **C** from the title or during play, set your preferences and choose **Save & Close**.

Expected folder structure:

```text
%AppData%\Balatro\Mods\
  LC86\
    LC86.json
    main.lua
    menu.lua
    assets\
    ...
  Steamodded (folder name may vary)\
    ...
```

Do not leave two LC86 copies in the Mods directory. The loader may detect duplicate mod IDs. Development builds 001–019 are superseded by this public numbering.

### Using the menu

1. Press C. Choose a tab.
2. Enter your starting values directly or select cards; each click adds a copy.
3. Use **Save & Close**, then start a new run to apply the setup.
4. During play, **Live Settings** changes the music and standard Rare Joker odds immediately, including future rerolls.
5. **Clear All** resets all saved choices to defaults when you save again. Starting setup changes do not alter the current run or regenerate a resumed run.

The side queue opens selected packs and uses queued vouchers or tags between rounds. Nightfall grants both an uneditioned Joker conversion to Negative and a targeted consumable duplication charge after each won round. Use its panel during blind selection or in the shop; already-Negative consumables duplicate without an edition.

See README.txt for exact card abilities and detailed mechanics.

## The LC86 collection

| Joker | Ability in brief |
|---|---|
| Lord Cabbage | Escalating round income, random playing cards, growing XMult |
| 8 Below | Eight random scoring-card retriggers, with enhancement chances |
| The Collector | Tarot, Planet and enhanced playing card collection |
| Remember | Played ranked cards gain permanent chips |
| Golden Retriever | Chips and Mult scale with cash |
| Copycat | Copies adjacent compatible Joker effects, with loop protection |
| Silver Shadow | +5 Mult per owned Joker, +2.5 permanent Mult per acquisition |
| The Trickster | Adds three levels to the played poker hand after scoring |
| Nightfall | Bank targeted Joker conversion and consumable duplication |
| Apex | X2 Chips, gaining X0.5 Chips per won round |

The Laboratory increases both Joker and consumable capacity. Andromeda adds three levels to one random visible hand. The Alchemist rewards prior Planet uses and creates three random Planet cards.

## Compatibility and limitations

- Intended target: Windows Steam, Steamodded 26.1002.0 and its compatible Lovely version. Other versions and mod combinations are not guaranteed.
- First release candidate: the latest Lua tests passed; clean-install and final in-game validation are pending. Report any issues rather than assuming every combination works.
- Unlocked card pool settings are temporary. They do not permanently unlock the profile or bypass all native bans. A challenge overrides the selected deck and stake. The boss selector forces a chosen boss each ante.
- Card property editing supports exposed numeric configuration fields only, not every hardcoded effect, such as a Red Seal retrigger without an exposed field.
- Rare odds affect standard new Joker rarity rolls, not all shop items. A 100% choice cannot guarantee a Rare if the pool is empty or a different rarity is explicitly requested.
- Extreme numeric settings can create huge workloads, freeze or crash the game. Start with modest values; back up your saves before experimenting.
- Some sandbox controls mark runs as seeded; modded runs may not qualify for normal progression.
- When updating or uninstalling, back up your save and finish or abandon runs using LC86 content first. Removing custom cards mid-run can break a save. Remove only the LC86 folder, not Lovely, Steamodded or other mods.

## Issue reporting

Please include your game version, Lovely and Steamodded versions, LC86 version, other installed mods, the control or card involved, steps to reproduce, and the visible error message. Avoid posting personal file paths or account details. Reproduce with only LC86 and its required dependencies where possible.

## Attribution and AI disclosure

LC86 Mod Laboratory is an unofficial, free fan modification by LC86 Media. LC86 Media designed the mechanics, directed the artwork and soundtrack, and tested development builds. Generative AI produced code, card artwork, icon and soundtrack material as part of the development process. AI was also used for documentation and promotional materials.

Balatro is developed by LocalThunk. Lovely and Steamodded are separate community projects; their dependencies are not bundled in this package. The mod requires your own copy of the game. No original Balatro art, music, executable or base-game files are distributed here. This release is not endorsed by LocalThunk or the loader developers.
