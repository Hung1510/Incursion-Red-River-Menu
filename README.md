# Incursion Red River – Item Menu (GiveMenu)

A fast, searchable item menu for **Incursion Red River**, built on UE4SS Lua.
Press **F9**, click (or type) to find an item, set the amount, click **GIVE**. The item goes into your stash.
The window can be dragged anywhere and remembers where you left it.

Inspired by [MenuTrucchi](https://www.nexusmods.com/incursionredriver/mods/350). That mod's item key only opens the game's built-in spawn menu. This one has its own English menu, built for speed.

```
+--------------------------------------------------------------------------+
| ITEM MENU      drag here to move                                    [X]  |
| Search:  545bp|                                               [Clear]    |
| All            |  5.45x39 BP              Ammo                      [^]  |
| Recent         |  PBS-4 545x39 Suppressor Attachments                    |
| Weapons        |  ...                                               [v]  |
| Ammo  ...      |                                                         |
| 5.45x39 BP  ·  Ammo  ·  stack 60                          1-2 of 2       |
| Amount [-10][-1][   250   ][+1][+10][1 stack][100]          [  GIVE  ]   |
| Gave 5.45x39 BP x250  ->  in your stash.                                 |
+--------------------------------------------------------------------------+
```

## Features

- **Mouse and keyboard**: click a category, click an item, click GIVE. Double-click an item to give it straight away.
- **Drag to move**: grab the title bar and drag. The position is saved in `GiveMenu/position.txt`.
- **Any amount**: click the amount box and type a number (up to 9,999,999), or use the -10 / -1 / +1 / +10 / 1 stack / 100 buttons.
- **Type to search**: just start typing. `ak74`, `545 bp`, `545bp`, `m4a1` and `ifak` all work. Punctuation is ignored, and if nothing matches it falls back to the letters in order.
- **Categories**: All, Recent, Weapons, Ammo, Magazines, Sights, Attachments, Gear, Medical, Food & Drink, Grenades & Melee, Keys & Quest, Barter, Money & Cases.
- **Recent**: the last 20 items you gave, kept between sessions.
- **Correct stacks**: the game's `AddItem` puts the whole amount in one slot, past the stack limit (for example 300 rounds in one slot of 60). This menu reads each item's stack size and gives one stack at a time.
- **Safe with mod items**: an item from a mod you don't have installed is refused, not given as a broken item.
- **Input capture**: while the menu is open, your keys and mouse don't move your character, turn the camera, reload, or open the inventory.
- **Console command** (needs the console, e.g. ConsoleEnablerMod): `give ak74m`, `give 545 bp 300`, `give cash 500000`.
- 865 items from the game's shop table, with English names.

## Controls

| Input | Action |
|---|---|
| **F9** | Open / close |
| Drag the title bar | Move the window |
| Click a category / item | Choose it |
| Double-click an item, **GIVE**, or Enter | Give |
| Letters, digits, Space | Search (or the amount, when the amount box is active) |
| Click the amount box, or Tab | Type an amount (Tab switches back to the search) |
| + / - (Shift: 10 at a time) | Change the amount |
| Up / Down, PgUp / PgDn, ^ / v buttons | Move through the list |
| Left / Right | Previous / next category |
| Backspace | Delete a character |
| Esc | Leave the amount box, clear the search, or close |

## Install

Needs **UE4SS experimental for UE5.6** (the stable UE4SS release does not load in this game). If you already use other UE4SS mods for IRR, you have it.

1. Extract the zip into the game folder (`...\steamapps\common\PROJECT QUARANTINE\`), or copy the `GiveMenu` folder into
   `...\steamapps\common\PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\`
2. Start the game and load into the hideout.
3. Press **F9**.

`GiveMenu/enabled.txt` turns the mod on. Delete it to turn the mod off, or delete the whole `GiveMenu` folder to remove it.

**Back up your saves first**: `%LOCALAPPDATA%\Test_C\Saved\SaveGames`. Items you give stay in your save after you remove the mod.

## Settings

Edit `GiveMenu/Scripts/config.lua`: hotkey, font size, starting position, largest amount, input capture on/off.

## Notes

- Items land in your **stash**. Leave room, because a full stash can't take them.
- Weapons arrive as their default build.
- Other UE4SS mods that bind single letter keys may still react while you type a search.
- If your game can't report when the mouse button is released, dragging works as click to pick up the window, move, click to drop it.

## Updating the item list

`GiveMenu/Scripts/items.lua` is generated from the game's shop table `DT_Vendor_Old`. After a game update, or to include items from your other mods:

```
python tools/gen_items.py DT_Vendor_Old.uasset DT_Vendor_Old.uexp GiveMenu/Scripts/items.lua
```

IRR-mod-merger leaves a merged copy (base game plus your mods) in
`<game>/irr-mod-merger-temp/pack_all/Test_C/Content/Blueprints/InventorySystem/Vendor/`.
You can also extract it from the game's paks with FModel.

## How it works

`GeneralGameInstance:AddItem(row, count)` is the call behind the game's `AddItem` console command. `row` is a row name in `DT_Vendor_Old`, which isn't always the item's own name: row `545x39_7N22` gives `ID_545x39_BP`. The generator maps every row to its item definition, so names and categories match what you actually get. The window is built from plain UMG pieces (CanvasPanel, Border, TextBlock) with fixed positions, so a click is a simple rectangle check.

## Credits

- MenuTrucchi (Nexus mod 350): the idea, and the in-game widget base.
- s10th24b (Safehouse Overhaul, Raid Skills): documenting `AddItem`, its stack behaviour, and safe UE4SS patterns for this game.
- UE4SS team.
