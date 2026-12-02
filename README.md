# KR Inventory

**Early release · OPEN//77 · OPX//77 · Lua / NativeUI (RmlUi)**

KR Inventory is a first, experimental visual alternative to [OPX Inventory](https://github.com/opx77-framework/opx_inventory) for Cyberpunk 2077 roleplay servers running OPEN//77. It is built directly on OPX Inventory, not a rewrite: the original inventory logic, integrations and visual language are retained, with a redesigned translucent grid and additional client-side interaction.

This project is currently **unmaintained**, provided as-is for the community. There is no support commitment, release schedule or guarantee of compatibility with future OPEN//77 or OPX versions. It is not affiliated with or endorsed by OPX, OPEN//77 or CD PROJEKT RED.

## Features

- 5-column grid with 40 slots by default, weight bar, cash balance and contextual item details.
- Every occupied slot shows the icon, name, stack quantity and total stack weight when available.
- Sort by name (A–Z) or total stack weight (heaviest first).
- Drag items between slots, including swapping occupied slots; a floating preview follows the cursor.
- Move the window by dragging the header, footer or their dividers (not buttons or item slots).
- Open/close with **I** (configurable/rebindable); **Esc** or the close button closes the window.
- Item actions are inherited from OPX: use, equip/unequip, show, give, inspect and destroy, depending on the item definition and server rules.
- Local persistence of window position and per-character slot layout; no additional database schema.
- English and Spanish UI, selectable in `config.lua`; original OPX list available as fallback.
- Original OPX stashes, staff commands, metadata, weapons/ammo, starter kit and provider API remain available. Stashes and staff views retain their original OPX menus.

## Screenshots

In-game evidence from the local test server, December 2, 2026. The current version uses lightweight vector pictograms, not extracted game textures.

![Inventory overview](docs/inventory-overview.webp)

![Dragging an item with a floating preview](docs/inventory-drag.webp)

## Dependencies

| Resource | Required? | Purpose |
| --- | --- | --- |
| `opx_core` | Yes | Character lifecycle, inventory provider, money, notifications and metadata |
| `opx_menu` | Yes | Original list fallback, stashes and staff views |
| `opx_dialog` | Yes | Confirmation, input and item/cash interaction dialogs |
| `open77_weapons >= 0.1.0` | Yes | Weapon and ammunition integration |
| `opx_target` | Optional | Give item/cash and show ID through player targeting |
| `open77_animations` | Optional | Give animation |
| `opx_needs` | Optional | Registers food and drinks, including starter water and bread |
| `opx_medical`, `opx_weapons`, `opx_shops`, `opx_vehiclekeys` | Optional | Item definitions or consumers of the inventory provider |
| `opx_chat` | Optional | Staff command help |

OPEN//77 client with NativeUI support and the database configured through OPEN//77 are needed. The underlying SQL table is `opx_inventories` (created automatically). The local visual test used OPEN//77 build `2.50.0+op77.271` with the original modular OPX resources; compatibility with newer OPX Infinity is not established.

## Installation

1. Back up your inventory database and server configuration.
2. Clone this repository as a resource directory called `kr_inventory` under your server's resources directory:
   ```bash
   git clone https://github.com/hectoresen/kr_inventory.git kr_inventory
   ```
3. In `opx_core/config.lua`, set the inventory provider to `kr_inventory` in the existing `Config.providers` table:
   ```lua
   inventory = 'kr_inventory',
   ```
4. Replace `opx_inventory` with `kr_inventory` in your server's resource selection, loading it after the required dependencies. **Do not run both inventory providers at the same time.** Consumers should resolve the provider via OPX Core, rather than hardcoding the original name.
5. Restart the server and reconnect. Verify the inventory with a test character before deploying publicly.

Existing OPX database records and event names are retained. The change of resource name may reset locally stored UI preferences; no item or money migration is intended. To roll back, stop KR Inventory, restore the original provider and selection, and restart.

## Configuration

Edit [config.lua](config.lua) and restart/reconnect.

```lua
Config.locale = 'en-EN'   -- English (default)
-- Config.locale = 'es-ES' -- Spanish
Config.key = 'I'
Config.currencySymbol = '$'
Config.visualGrid = true
```

| Setting | Default / behavior |
| --- | --- |
| `Config.locale` | `en-EN` or `es-ES`; legacy locale aliases retained |
| `Config.key` | I; players may rebind in key settings |
| `Config.visualGrid` | true; false restores original OPX list |
| `Config.currencySymbol` | $; presentation only |
| `Config.pockets` | 40 slots, 30,000 g |
| `Config.stash` | 50 slots, 100,000 g, 4 m interaction distance |
| `Config.giveDistance` / `Config.saveSeconds` | 3 m / 5 s |
| `Config.starterItems` | ID card, water, bread when registered |
| `Config.versionCheck` | false; upstream update checker disabled |

Other settings cover cash, targeting, weapon slots, ammo sync, rate limits and starter items. The inventory registers the ID card; other resources register items and their behavior. The grid's built-in translations cover common OPX items; custom item labels/descriptions and external dialogs depend on their owning resources.

## Staff commands

Grant the applicable ACL permissions (`command.giveitem`, `command.giveweapon`, `command.removeitem`, `command.clearinventory`, `command.inventory`). A loaded character is required.

| Command | Purpose |
| --- | --- |
| `/giveitem me water 5` | Give five water items (requires opx_needs) |
| `/giveitem me bread 3` | Give bread |
| `/giveitem me soda 2` | Give soda |
| `/removeitem me water 2` | Remove items |
| `/giveweapon <id\|me> <weaponItem> [ammo]` | Give registered weapon |
| `/inventory <id>` | Staff read-only view |
| `/clearinventory me` | Clear all items; destructive |

Server console commands omit the slash and use the numeric player ID instead of `me`; the staff view is in-game only.

## For developers

KR Inventory retains the OPX Inventory synchronous export contract ([types.lua](types.lua)) and original `opx_inventory:*` / `opx:inventory:*` events. Resolve the inventory provider from OPX Core, e.g.:

```lua
local provider = exports.opx_core:GetProvider('inventory')
-- Use the provider's RegisterItem, RegisterUsable, AddItem, etc.
```

- Server exports: `RegisterItem`, `UnregisterItem`, `RegisterUsable`, `AddItem`, `RemoveItem`, `HasItem`, `CanCarry`, `GetItems`, `GetItemNames`, `OpenStash`.
- Client exports: `GetItemCount`, `HasItem`, `GetItems`, `GetItemNames`; counts event `opx:inventory:counts`.
- `server/`: original authoritative inventory logic, persistence, limits, actions and validation.
- `client/modules/ui.lua`: OPX snapshot and action adapter.
- `client/modules/grid.lua`, `ui/inventory.rml`, `ui/inventory.rcss`: NativeUI rendering, pointer events and visual layout.
- `client/modules/layout.lua`: reconcile, move/swap and sort presentation slots.
- `client/modules/preferences.lua`: local KVP/JSON storage; preferences are not synchronized across clients or server addresses.
- `locales/`: localized strings. Add translations without changing server item IDs.

Slot moves and sorting are **client-side presentation only**. They do not change authoritative item quantities, weights, cash, or permissions. The server still validates actions, distance, capacity and ownership. No debug resource or native RTTI access is required.

## Development checks

From the resource root, with Lua 5.4 and Busted installed:

```bash
busted tests
```

The included specs cover Lua syntax, slot reconciliation, sorting, item movement, mocked NativeUI interactions and preference restoration. They are not a substitute for in-game tests.

## Status and limitations

The grid and drag preview were visually checked in-game on the original test branch. The standalone resource name and installation are not yet independently runtime-tested. Automated Lua tests and full multiplayer regression tests were not run for this publication. Native game icon rendering was investigated but not established; no extracted game icon library is bundled. There is no active maintenance or production-readiness guarantee.

## Attribution and license

Based directly on [OPX Inventory](https://github.com/opx77-framework/opx_inventory), pinned upstream commit [02ab4e771fb730edf180fa359b3cab5d7cdcabfb](https://github.com/opx77-framework/opx_inventory/tree/02ab4e771fb730edf180fa359b3cab5d7cdcabfb). Original project: OPX//77, Luís MOUTA and contributors. See [NOTICE](NOTICE.md) for provenance and license scope.

KR Inventory's original additions are provided under the [MIT License](LICENSE), without warranty. OPX//77 publicly states that its framework is MIT licensed; the pinned legacy resource itself contains no separate LICENSE file. The upstream copyright and license scope are not replaced by this project's license. Game trademarks and screenshot content remain with their respective owners.
