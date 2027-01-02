# Unassigned Plus

Adds an **Unassigned Plus** tab to the **Property Owned** menu in the map, placed next to the vanilla Unassigned Ships tab. It filters your unassigned ships by Type, Ship class, Model, Size, Behaviour, Current order, Inventory, Docked, Failed Orders, Pilot, Hull, System, Sector, Sector owner, Owner relation and, if you set it up, Name prefix and groups them by the same, with optional collapsible and nested groups. You can add more such tabs in the game, each with its own name, icon, filter and grouping.

## Features

- **Unassigned Plus tab**: A dedicated tab in the Property Owned menu lists all unassigned ships with the same ship rows as the vanilla view - hull bars, action buttons, and sub-expansion all work exactly as in the vanilla tab.
- **Several tabs**: Add up to nine tabs on the fly, for example one for miners and one for large fighters. Each tab has its own name, icon, filter and grouping.
- **Filter**: Every tab can show only ships of one or more **Types**, **Ship classes**, **Models**, **Sizes**, **Behaviours**, **Current orders**, **Pilots**, **Hull** levels, **Systems**, **Sectors**, **Sector owners** and **Owner relations**, or only those with or without **Inventory**, **Docked** or **Failed Orders**. The settings are folded into one line that says what the tab shows.
- **Flexible grouping**: Ships can be grouped by up to three levels in any sequence: **Type** (Purpose), **Ship class**, **Model**, **Size**, **Behaviour**, **Current order**, **Inventory**, **Docked**, **Failed Orders**, **Pilot**, **Hull**, **Owner relation**, **Sector owner**, **System**, **Sector**, **Name prefix**. Every group shows the number of its ships.
- **One button for all**: The **+/-** button in front of the tab name opens all groups, with a second click all ships with docked ships, and collapses everything again.
- **Ships in construction**: Optionally listed at the end of every tab whose filter they match.
- **Nested groups**: With two or three grouping levels, enable the **Nested groups** checkbox to render groups as a nested tree of headers rather than flat concatenated labels.
- **Collapsible groups**: Enable the **Collapsible** checkbox to add +/- toggle buttons to group headers. Collapsed state is preserved when re-opening the tab.
- **Group ordering**: Purpose groups follow a logical role order (Fight, Auxiliary, Trade, Mine, Salvage, Dismantling, Build, Other, Space Suit); Size groups are sorted largest-first; Owner relation groups go from your own sectors over allies to hostile ones; Pilot groups go from you over five stars to none; Hull groups start with 100%; Inventory, Docked and Failed Orders groups start with "Yes"; all others are sorted alphabetically.
- **Save configuration**: When the **Save Tab configuration on change** option is enabled (default: on), all tabs with their settings are kept in the save file and restored on the next session.
- **Hide vanilla tab**: Optionally hide the original Unassigned Ships tab to reduce clutter.
- **Tab positioning**: The tab is placed immediately after the vanilla Unassigned Ships tab.
- **Compatible with X4 8.00 and 9.00**.

## Requirements

All of these mods are needed. If one is missing, the game does not load Unassigned Plus and its tab does not appear.

- **X4: Foundations**: Version **8.00HF4** or higher and **UI Extensions and HUD**: Version **v8.0.4.x** or higher by [kuertee](https://next.nexusmods.com/profile/kuertee?gameId=2659):
  - Available on Nexus Mods: [UI Extensions and HUD](https://www.nexusmods.com/x4foundations/mods/552)
  - With **Star Wars Interworlds** the version inside that mod is too old. Install the version for 8.00 and then [kuertee UI Extensions and HUD for SWI](https://www.nexusmods.com/x4foundations/mods/2134), which loads it after Star Wars Interworlds.
- **X4: Foundations**: Version **9.00** or higher and **UI Extensions and HUD**: Version **v9.0.0.5** or higher by [kuertee](https://next.nexusmods.com/profile/kuertee?gameId=2659).
- **Mod Support APIs**: Version 1.95 or higher by [SirNukes](https://next.nexusmods.com/profile/sirnukes?gameId=2659):
  - Available on Steam: [SirNukes Mod Support APIs](https://steamcommunity.com/sharedfiles/filedetails/?id=2042901274)
  - Available on Nexus Mods: [Mod Support APIs](https://www.nexusmods.com/x4foundations/mods/503).
- **Options Helper**: Version 1.30 or higher by [Chem O`Dun](https://next.nexusmods.com/profile/ChemODun/mods?gameId=2659):
  - Available on Steam: [Options Helper](https://steamcommunity.com/sharedfiles/filedetails/?id=3715253556)
  - Available on Nexus Mods: [Options Helper](https://www.nexusmods.com/x4foundations/mods/2089)
- **Print Extension List**: Version 1.00 or higher by [Chem O`Dun](https://next.nexusmods.com/profile/ChemODun/mods?gameId=2659):
  - Available on Steam: [Print Extension List](https://steamcommunity.com/sharedfiles/filedetails/?id=3770927339)
  - Available on Nexus Mods: [Print Extension List](https://www.nexusmods.com/x4foundations/mods/2191)
- **Lua Log API**: Version 1.01 or higher by [Chem O`Dun](https://next.nexusmods.com/profile/ChemODun/mods?gameId=2659):
  - Available on Steam: [Lua Log API](https://steamcommunity.com/sharedfiles/filedetails/?id=3823580916)
  - Available on Nexus Mods: [Lua Log API](https://www.nexusmods.com/x4foundations/mods/2473)

## Installation

- **Steam Workshop**: [Unassigned Plus](https://steamcommunity.com/sharedfiles/filedetails/?id=3715487702) - only for **Game version 9.00** with latest Steam version of the `UI Extensions and HUD` mod.
- **Nexus Mods**: [Unassigned Plus](https://www.nexusmods.com/x4foundations/mods/2090)

### Update from version 8.00.02

- Your saved grouping is kept. Only a fourth grouping level is dropped.
- Nexus Mods: the new version has to overwrite the files of the old one. Then check in the list of extensions that there are not two mods with the name **Unassigned Plus**. If there are, remove the one whose id is not `ws_3715487702` (the `id` is in the file `content.xml` in the folder of the mod).

## Save state

**No** (removing the extension does not break saves).

## Usage

Open the map, switch to the **Property Owned** panel, and click the **Unassigned Plus** tab in the tab strip.

![Unassigned Plus tab](docs/images/property_owned_unassigned_plus.png)

### Tabs

The first row says in one line what the tab shows, for example "Fight, L, Hold Position | Group by: Name prefix, Sector". The settings behind it are folded:

- The arrow at the left shows or hides the settings of the tab.
- **+** copies this tab and opens the copy, up to nine tabs.
- **X** removes this tab after a question, which goes away by itself after 15 seconds. The first tab stays.

The **+/-** button in front of the tab name works on all collapsible groups and all ships with docked ships. The first **+** opens the groups, the next one the ships with docked ships, **-** collapses everything. It is there only when the tab has something to expand.

![Several tabs](docs/images/tabs.png)

With the settings shown, the next row belongs to the tab itself:

- The icon list sets the icon of the tab. **Automatic** follows the filter: the icon of the chosen map symbol or ship class, else of the type, else of the current order or the behaviour, else of the inventory, else of the size, each only when a single entry is chosen. All icons are in the round style of the game's own tabs, and the list also has some neutral ones and one for every ship symbol of the map, for example a scout, a frigate or a carrier, and one for almost every order of the game, for example a patrol, AutoMine or a dock. With **Star Wars Interworlds** it also offers the symbols of the ships you have in the list, for example an X-wing or a YT-1300.
- The name field renames the tab. Without a name of its own a tab is named after its filter, for example "Mine, L". Clear the field to return to that. A tab you have renamed keeps its name when you change its filter; the option **Keep the names of renamed tabs** can switch that off.

![List of icons](docs/images/icons.png)

### Filter

The filter has fifteen lists: **Type**, **Ship class**, **Size**, **Behaviour**, **Current order**, **Inventory**, **Failed Orders**, **Docked**, **Model**, **Pilot**, **Hull**, **Owner relation**, **Sector owner**, **System** and **Sector**. In each list you can choose **several entries**: a click adds an entry and gives it a tick, another click takes it out, and **All** clears the list. A ship is shown when it matches one of the chosen entries in every list, for example "Corvette + Frigate, M"; ships docked at it appear below it as in the original tab, whatever their own type, class or size.

![Several entries in one list](docs/images/filter.png)

**Ship class** is what the game calls "Ship Type" in the information of a ship, for example Corvette, Frigate or Destroyer.

**Name prefix** is one more list, for example "TL" for "TL - Barbarossa". It is there only after you have set a length or a separator in the options; hold the mouse over the list to see the rule.

**Map symbol** is another one, only with **Star Wars Interworlds**: that mod has about 100 symbols for its ships, while the game calls very different ones just "Carrier". The list and the group headers show each symbol as a picture with the name it has in the files of that mod, for example "ship_l_sw_interdictor" or "ship_sw_x_wing". Some symbols look the same, only the names differ. In the plain game type, class and size already tell the same.

**Behaviour** is the default behaviour of a ship, or its repeat orders. The ship may be doing something else right now.

**Current order** is what the ship is doing right now, for example Attack or Dock, also when that belongs to its behaviour. It changes all the time, so ships come and go in such a tab.

**Inventory**, **Docked** and **Failed Orders** offer Yes and No: whether the pilot carries something, as in the tab "Ships with Inventory" of the game, whether the ship is docked right now, and whether an order of the ship has failed, as the orange order icon in the lists of the game.

**Model** is the model of the ship, for example Nova Vanguard.

**Pilot** is who flies the ship right now: you (Player), nobody (None) or an AI pilot with 0 to 5 full stars.

**Hull** has three levels: 100%, 50-99% and 0-49%.

**System** is the star system the ship is in, known also while it is in a superhighway. **Sector** is where the ship is now, and **Sector owner** the faction that owns that sector, or "Ownerless". If the story renames a sector, its old name can still be shown in the filter.

The list **Sector** starts with two entries that move with you:

- **Current sector** - the sector of the object you have selected or, if nothing is selected, the sector you clicked last on the map.
- **Player's current sector** - the sector you are in now.

**Owner relation** is what the owner of that sector is to you, in the levels the game itself shows for a faction: Ally, Friend, Neutral, Enemy or Hostile. Every ship is in exactly one of them. Your own sectors are an entry of their own. Sectors without an owner count as Neutral, or as "Ownerless" when you choose that in the options. For example, "Enemy + Hostile" shows every ship in dangerous space.

The list of ship classes offers what your unassigned ships of the chosen type and size have, the list of map symbols also follows the chosen ship class, the list of behaviours follows all of these, the list of models follows these, the list of current orders follows these, the list of sector owners follows all the others, the list of systems also follows the chosen owner, the list of sectors also the chosen system, and the list of name prefixes follows all the others. When you change the filter and no ship has any of the chosen classes, symbols, behaviours or models any more, that list returns to All. Any other choice stays, also while no ship has it.

### Grouping

Below the filter are the lists **Group by** and two times **Then by**. Every group header shows the number of its ships.

![Grouping dropdown](docs/images/dropdown.png)

Available options:

- **None** - no grouping; ships listed flat, same as vanilla.
- **Type** - group by ship role: Fight, Trade, Mine, Salvage, Dismantling, Build, Auxiliary, Other, and Space Suit for your people in space.
- **Ship class** - group by Corvette, Frigate, Destroyer and so on.
- **Model** - group by the model of the ship.
- **Map symbol** - group by the symbol on the map, only with Star Wars Interworlds.
- **Size** - group by hull class: XL, L, M, S, XS.
- **Behaviour** - group by the ship's default behaviour, or by its repeat orders.
- **Current order** - group by what the ship is doing right now.
- **Inventory**, **Docked**, **Failed Orders** - two groups each, Yes and No.
- **Pilot** - group by who flies the ship: you, an AI pilot by stars, or nobody.
- **Hull** - group by 100%, 50-99% and 0-49%.
- **Owner relation** - group by what the owner of the ship's current sector is to you.
- **Sector owner** - group by the faction that owns the ship's current sector.
- **System** - group by the star system the ship is in.
- **Sector** - group by the ship's current sector.
- **Name prefix** - group by the beginning of the ship name, for example "TL" for "TL - Barbarossa". Ships without one are listed last under "No prefix". The options below set how the prefix is found; hold the mouse over the list to see the rule. Offered only after you have set a length or a separator there.

![Grouping applied](docs/images/grouping.png)

### Collapsible

Visible when any grouping is active. When checked, each group header gains a **+/-** toggle button. Groups start expanded. Which groups are collapsed is remembered until the grouping changes or a save is loaded.

![Collapsible groups](docs/images/collapsible.png)

### Nested groups

Visible with two or three grouping levels. When checked, the groups form a tree: the first level has the top headers, each of which contains headers of the second level, and so on. When unchecked, the combined label (e.g. "Fight / Small (S)") is used as a single flat header.

![Nested groups](docs/images/hierarchical.png)

### Sorting

The sorting buttons take effect immediately when on grouped objects, mostly inside a groups.
But in addition the sorting by size and sector has also effect on groups itself.

![Sorting by size](docs/images/sorting_size.png)

### Extension options

**Options Menu > Extension options > Unassigned Plus**:

![Extension options](docs/images/options.png)

- **Hide Original Unassigned Ships Tab**: When enabled, the vanilla Unassigned Ships tab is removed from the tab strip. Disabled automatically if the vanilla tab was already hidden by another mod.
- **Save Tab configuration on change**: When enabled (default), all tabs with their settings are saved to the game save whenever they change and restored automatically on the next session.
- **Keep the names of renamed tabs**: A tab you have renamed keeps its name when you change its filter (default: on). When disabled, the tab is then named after its new filter.
- **Show ships in construction**: Lists your ships in construction at the end of every tab whose filter they match (default: off). They have no order yet, so a tab with a filter for behaviour or current order does not show them, and neither does one for pilot, hull or name prefix. Their sector is that of the shipyard.
- **Owner relation of ownerless sectors**: **Neutral** (default) or **Ownerless**. Decides where ships in sectors without an owner are listed in the filter and the grouping by owner relation. The sector owner is "Ownerless" either way.
- **Name prefix is found by**: **Length** (default) or **Separator**.
- **Length**: The prefix is this number of characters at the beginning of the ship name, up to 20, in any alphabet. A shorter name is a prefix as a whole. Default: 0, which means no prefixes: the tab then does not offer them.
- **Separator**: The prefix is the text of the ship name before the first separator. A ship without the separator in its name has no prefix. Default: " - " (space, dash, space). An empty separator means no prefixes.
- **Debug Level**: Writes details to the debug log, for a report to the author.

## Credits

- **Author**: Chem O`Dun, on [Nexus Mods](https://next.nexusmods.com/profile/ChemODun/mods?gameId=2659) and [Steam Workshop](https://steamcommunity.com/id/chemodun/myworkshopfiles/?appid=392160)
- *"X4: Foundations"* is a trademark of [Egosoft](https://www.egosoft.com).

## Acknowledgements

- [EGOSOFT](https://www.egosoft.com) - for the X series.
- [kuertee](https://next.nexusmods.com/profile/kuertee?gameId=2659) - for the `UI Extensions and HUD` that makes this extension possible.
- [SirNukes](https://next.nexusmods.com/profile/sirnukes?gameId=2659) - for the `Mod Support APIs` that power the UI hooks and options menu.

## Changelog

### [8.01.02] - 2027-01-??

- **Added**
  - Filter and grouping by inventory, docked, failed orders, model, pilot, hull and system
  - Filter by name prefix

### [8.01.01] - 2027-01-01

- **Added**
  - Several tabs, each with its own name, icon, filter and grouping
  - Filter by type, ship class, size, behaviour, current order, sector, sector owner and the relation of that owner to you
  - Filter for the sector selected on the map and for the sector you are in
  - Grouping by ship class, current order, sector owner, owner relation and name prefix
  - Option to show ships in construction
  - Star Wars Interworlds: filter and grouping by map symbol
  - Bulgarian translation
- **Changed**
  - Up to three grouping levels instead of four
  - The button to expand or collapse all groups is now in front of the tab name and also opens docked ships
  - "Order" is now "Behaviour", "Hierarchical" is now "Nested groups"
  - **New required mods**: `Print Extension List` and `Lua Log API`, and `Options Helper` 1.30 or higher
  - **Nexus Mods**: let the new version overwrite the old files, then check that the mod is not listed twice. If it is, remove the one whose id is not `ws_3715487702`
- **Fixed**
  - Ships with repeat orders were listed under "Hold Position"
  - Nested groups: the **+/-** button of a ship with docked ships was not indented with its ship (game version 9.00)

### [8.00.02] - 2026-06-27

- **Changed**
  - On Steam: restricted to game version 9.0 or higher

### [8.00.01] - 2026-04-27

- **Added**
  - Initial public version.
