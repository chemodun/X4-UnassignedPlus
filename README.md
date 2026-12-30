# Unassigned Plus

Adds an **Unassigned Plus** tab to the **Property Owned** menu in the map, placed next to the vanilla Unassigned Ships tab. It filters your unassigned ships by Type, Size and Order and groups them by Type, Size, Order, Sector or Name prefix, with optional collapsible groups and hierarchical nesting. You can add more such tabs in the game, each with its own name, icon, filter and grouping.

## Features

- **Unassigned Plus tab**: A dedicated tab in the Property Owned menu lists all unassigned ships with the same ship rows as the vanilla view - hull bars, action buttons, and sub-expansion all work exactly as in the vanilla tab.
- **Several tabs**: Add up to nine tabs on the fly, for example one for miners and one for large fighters. Each tab has its own name, icon, filter and grouping.
- **Filter**: Every tab can show only ships of one **Type**, one **Size** and one **Order**.
- **Flexible grouping**: Ships can be grouped by up to three levels in any sequence: **Type** (Purpose), **Size**, **Order**, **Sector**, **Name prefix**.
- **Ships in construction**: Optionally listed at the end of every tab whose filter they match.
- **Hierarchical groups**: When multiple grouping dimensions are selected, enable the **Hierarchical** checkbox to render groups as a nested tree of headers rather than flat concatenated labels.
- **Collapsible groups**: Enable the **Collapsible** checkbox to add +/- toggle buttons to group headers. A master expand/collapse button appears in the section header row. Collapsed state is preserved when re-opening the tab.
- **Group ordering**: Purpose groups follow a logical role order (Fight, Auxiliary, Trade, Mine, Salvage, Build, Other); Size groups are sorted largest-first; Order, Sector and Name prefix groups are sorted alphabetically.
- **Save configuration**: When the **Save Tab configuration on change** option is enabled (default: on), all tabs with their settings are kept in the save file and restored on the next session.
- **Hide vanilla tab**: Optionally hide the original Unassigned Ships tab to reduce clutter.
- **Tab positioning**: The tab is placed immediately after the vanilla Unassigned Ships tab.
- **Compatible with X4 8.00 and 9.00**.

## Requirements

- **X4: Foundations**: Version **8.00HF4** or higher and **UI Extensions and HUD**: Version **v8.0.4.x** or higher by [kuertee](https://next.nexusmods.com/profile/kuertee?gameId=2659):
  - Available on Nexus Mods: [UI Extensions and HUD](https://www.nexusmods.com/x4foundations/mods/552)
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

## Save state

**No** (removing the extension does not break saves).

## Usage

Open the map, switch to the **Property Owned** panel, and click the **Unassigned Plus** tab in the tab strip.

![Unassigned Plus tab](docs/images/property_owned_unassigned_plus.png)

### Tabs

The first row belongs to the tab itself:

- **-** / **+** at the left hides or shows the filter and grouping rows.
- The icon list sets the icon of the tab. **Automatic** follows the filter: the icon of the chosen type, else of the chosen size.
- The name field renames the tab. Without a name of its own a tab is named after its filter, for example "Unassigned Plus: Mine, Large (L)". Empty the field to return to that.
- **+** at the right adds a copy of this tab and opens it, up to nine tabs.
- **X** removes this tab. The first tab stays.

### Filter

The second row has three lists: **Type**, **Size** and **Order**. A ship is shown when it matches all three; ships docked at it appear below it as in the original tab, whatever their own type or size. The **Order** list offers the orders your unassigned ships have right now.

### Grouping

The third row has the lists **Group by** and two times **Then by**.

![Grouping dropdown](docs/images/dropdown.png)

Available options:

- **None** - no grouping; ships listed flat, same as vanilla.
- **Type** - group by ship role: Fight, Trade, Mine, Salvage, Build, Auxiliary, Other.
- **Size** - group by hull class: XL, L, M, S, XS.
- **Order** - group by the ship's default order, or by its repeat orders.
- **Sector** - group by the ship's current sector.
- **Name prefix** - group by the beginning of the ship name, for example "TL" for "TL - Barbarossa". Ships without one are listed last under "No prefix". The options below set how the prefix is found.

![Grouping applied](docs/images/grouping.png)

### Hierarchical checkbox

Visible when any grouping is active. When checked, multi-dimension groups are rendered as a nested tree: the first dimension forms top-level group headers, each of which contains sub-headers for the second dimension, and so on. When unchecked, the combined label (e.g. "Fight / Small") is used as a single flat header.

![Hierarchical view](docs/images/hierarchical.png)

### Collapsible checkbox

Visible when any grouping is active. When checked, each group header gains a **+/-** toggle button. The section header row also gains a master button to expand or collapse all groups at once. Groups start expanded; collapsed state is remembered until the grouping mode changes.

![Collapsible groups](docs/images/collapsible.png)

#### Collapse all button

When collapsible groups are enabled, a master toggle button appears in the section header row. Clicking it collapses or expands all groups at once.

![Collapsed hierarchical groups](docs/images/collapse_all.png)

### Sorting

The sorting buttons take effect immediately when on grouped objects, mostly inside a groups.
But in addition the sorting by size and sector has also effect on groups itself.

![Sorting by size](docs/images/sorting_size.png)

### Extension options

**Options Menu > Extension options > Unassigned Plus**:

![Extension options](docs/images/options.png)

- **Hide Original Unassigned Ships Tab**: When enabled, the vanilla Unassigned Ships tab is removed from the tab strip. Disabled automatically if the vanilla tab was already hidden by another mod.
- **Save Tab configuration on change**: When enabled (default), all tabs with their settings are saved to the game save whenever they change and restored automatically on the next session.
- **Show ships in construction**: Lists your ships in construction at the end of every tab whose filter they match (default: off). They have no order yet, so a tab with an order filter does not show them.
- **Name prefix is found by**: **Separator** or **Regular expression**.
- **Separator**: The prefix is the text of the ship name before the first separator. Default: " - " (space, dash, space).
- **Regular expression**: The prefix is the first group in brackets, or the whole match without a group. For example `^(\w+) ` takes the first word, and `^\[(.*?)\]` the text in square brackets at the beginning. Supported are `.`, `[ ]`, `\d`, `\w`, `\s`, `\b`, `^`, `$`, `|`, `( )`, `(?: )`, `*`, `+`, `?`, `{m,n}`, their lazy forms, and `(?i)` at the beginning to ignore the case of the letters A to Z. An expression that is not valid or takes too long is reported in the tab.
- **Debug Level**: Writes details to the debug log, for a report to the author.

## Credits

- **Author**: Chem O`Dun, on [Nexus Mods](https://next.nexusmods.com/profile/ChemODun/mods?gameId=2659) and [Steam Workshop](https://steamcommunity.com/id/chemodun/myworkshopfiles/?appid=392160)
- *"X4: Foundations"* is a trademark of [Egosoft](https://www.egosoft.com).

## Acknowledgements

- [EGOSOFT](https://www.egosoft.com) - for the X series.
- [kuertee](https://next.nexusmods.com/profile/kuertee?gameId=2659) - for the `UI Extensions and HUD` that makes this extension possible.
- [SirNukes](https://next.nexusmods.com/profile/sirnukes?gameId=2659) - for the `Mod Support APIs` that power the UI hooks and options menu.

## Changelog

### [8.00.03] - 2027-01-??

- **Added**
  - Several tabs, added, named and removed in the tab itself, each with its own icon, filter and grouping
  - Filter by type, size and order
  - Grouping by name prefix, found by a separator or a regular expression
  - Option to show ships in construction in the tabs whose filter they match
- **Changed**
  - Three lists instead of one for the grouping, with up to three levels
  - `Print Extension List` and `Lua Log API` are required, `Options Helper` from version 1.30
  - **Important for the Nexus Mods version**: the id of the extension is now `ws_3715487702`, the same as on Steam. Remove the old version before installing this one, otherwise the extension can appear twice
- **Fixed**
  - Grouping by order: a ship with repeat orders gets a group of its own, such as "Repeat Orders: Collect Drops", and is no longer listed under "Hold Position"

### [8.00.02] - 2026-06-27

- **Changed**
  - On Steam: restricted to game version 9.0 or higher

### [8.00.01] - 2026-04-27

- **Added**
  - Initial public version.
