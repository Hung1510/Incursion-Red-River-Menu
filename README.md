# Incursion Red River – Item Menu (GiveMenu)

A fast, searchable item menu for **Incursion Red River**, built on UE4SS Lua.
Press **F9**, type part of a name, choose an amount, press **Enter**. The item goes into your stash.

Inspired by [MenuTrucchi](https://www.nexusmods.com/incursionredriver/mods/350). That mod's item key only opens the game's built-in spawn menu. This one has its own English menu, built for speed.

```
ITEM MENU                                        F9 / Esc: close
<  Sights   Weapons   [ ALL ]   Recent   Ammo  >
Search: 545bp_
----------------------------------------------------------------
>> 5.45x39 BP   (Ammo)
    PBS-4 545x39 Suppressor   (Attachments)
----------------------------------------------------------------
5.45x39 BP   1 / 2
Amount:  < 200 >
Gave 5.45x39 BP x200  ->  check your stash.
```

## Features

- **Type to search**: just start typing, no click or text box needed. `ak74`, `545 bp`, `m4a1` and `ifak` all work. Punctuation is ignored, and if nothing matches it falls back to the letters in order.
- **Categories**: All, Recent, Weapons, Ammo, Magazines, Sights, Attachments, Gear, Medical, Food & Drink, Grenades & Melee, Keys & Quest, Barter, Money & Cases.
- **Recent**: the last 20 items you gave, kept between sessions.
- **Correct stacks**: the game's `AddItem` puts the whole amount in one slot, past the stack limit (for example 300 rounds in one slot of 60). This menu reads each item's stack size and gives one stack at a time.
- **Safe with mod items**: an item from a mod you don't have installed is refused, not given as a broken item.
- **Keyboard capture**: while the menu is open, your typing doesn't move your character, reload, or open the inventory.
- **Console command** (needs the console, e.g. ConsoleEnablerMod): `give ak74m`, `give 545 bp 300`, `give cash 500000`.
- 865 items from the game's shop table, with English names.

## Controls

| Key | Action |
|---|---|
| **F9** | Open / close |
| letters, digits, Space | Search |
| Backspace | Delete a character |
| Esc | Clear the search, or close if it is empty |
| Up / Down | Select |
| PgUp / PgDn, Home / End | Jump |
| Tab / Shift+Tab | Next / previous category |
| Left / Right | Amount (1 … 1,000,000) |
| Enter | Give |

## Install

Needs **UE4SS experimental for UE5.6** (the stable UE4SS release does not load in this game). If you already use other UE4SS mods for IRR, you have it.

1. Copy the `GiveMenu` folder into
   `...\steamapps\common\PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\`
2. Start the game and load into the hideout.
3. Press **F9**.

`GiveMenu/enabled.txt` turns the mod on. Delete it to turn the mod off, or delete the whole `GiveMenu` folder to remove it.

**Back up your saves first**: `%LOCALAPPDATA%\Test_C\Saved\SaveGames`. Items you give stay in your save after you remove the mod.

## Settings

Edit `GiveMenu/Scripts/config.lua`: hotkey, amount steps, rows shown, font size, panel position, keyboard capture on/off.

## Notes

- Items land in your **stash**. Leave room, because a full stash can't take them.
- Weapons arrive as their default build.
- Other UE4SS mods that bind single letter keys may still react while you type a search.

## Updating the item list

`GiveMenu/Scripts/items.lua` is generated from the game's shop table `DT_Vendor_Old`. After a game update, or to include items from your other mods:

```
python tools/gen_items.py DT_Vendor_Old.uasset DT_Vendor_Old.uexp GiveMenu/Scripts/items.lua
```

IRR-mod-merger leaves a merged copy (base game plus your mods) in
`<game>/irr-mod-merger-temp/pack_all/Test_C/Content/Blueprints/InventorySystem/Vendor/`.
You can also extract it from the game's paks with FModel.

## How it works

`GeneralGameInstance:AddItem(row, count)` is the call behind the game's `AddItem` console command. `row` is a row name in `DT_Vendor_Old`, which isn't always the item's own name: row `545x39_7N22` gives `ID_545x39_BP`. The generator maps every row to its item definition, so names and categories match what you actually get. The panel uses the same widget technique as MenuTrucchi.
