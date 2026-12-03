# Inventory enhancement — working plan

Status: WIP, 2026-12-03. Branch `enhancement/inventory`, based on `main`. No merge, deployment or production migration is authorized by this work.

## User objective

Evolve KR Inventory towards the functional breadth of Open2077 LightRP's inventory, including realistic item art and richer actions. Preserve KR's blue visual identity, existing NativeUI (RmlUi) implementation, Lua/OPX integration, translations, current item IDs and existing player data. Do not simply replace the resource or import the LightRP gamemode. Do not assume new gameplay semantics or dependencies are approved.

## Evidence / upstream references

Reference snapshot: Open2077/light-rp commit `9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc`.

- [Inventory UI](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/ui/src/features/inventory/Inventory.tsx): worn/pockets/secondary inventory, hotbar, search, double click, shift transfer, contextual menu, stack splitting, quantities and confirmation. Updates are server-driven.
- [ItemArt](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/ui/src/features/inventory/ItemArt.tsx): template-owned local PNG/WebP art, allowlisted wardrobe images and vector fallback. This is not a live 3D item renderer.
- [Wardrobe extraction](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/system/open77_wardrobe_ui/tools/build-icons.py): WolvenKit CLI exports original Cyberpunk atlas descriptors (.inkatlas) and textures (.xbm); UV rectangles identify individual icons; clothing mappings use appearanceName and body family.
- [Item art provenance](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/docs/item-art-prompts.md): many item illustrations are AI-generated PNGs, not native game textures.
- [Weapon asset importer](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/tools/import-weapon-assets.py): external wiki art and native record mappings; verify provenance/rights before reuse.
- [LightRP server inventory](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/server/modules/inventory.lua): server-side inventory identities, slots and snapshots.

The user reports permission from the LightRP team to use their code as a basis. Verify upstream code license/attribution and separately the rights to game art and third-party assets before distributing. Do not bundle extracted assets in this initial change.

## Current baseline and functional gap

| Capability | KR baseline | Target / risk |
| --- | --- | --- |
| Art | SVG pictograms, slot/details/drag | Native-looking images; local allowlisted mapping and fallback. |
| Grid | 40 slots, sorting, move/swap, local preferences | Preserve visual language; server slots only if explicitly designed. |
| Search | No search in current inventory.rml | Client-side filtering without changing slots. |
| Context actions | Use, equip, unequip, give, show, inspect, drop/destroy, cash | Audit actual server semantics; add shortcuts, quantity UI and confirmations as appropriate. Destroy is NOT equivalent to dropping recoverable items. |
| Stacks | OPX stack limits; local grid rearrangement | True split/merge requires authoritative stack identities and persistence; do not fake it with UI. |
| Secondary inventories | OPX stash menu, existing access checks | Unified grid for pockets and stashes; ground/trunk require separate integrations and access validation. |
| Hotbar | Existing weapon slots; no general 1–5 item hotbar in current grid | Define binding conflicts, persistence and server validation first. |
| Clothing | Not established as inventory-integrated | Audit character appearance/wardrobe ownership; do not import another character system. |
| Armament | OPX weapon instances and ammo sync | Compare equip/unequip, serials, ammo, reload and optional grenades; preserve contracts. |
| Item effects | Owned by registering resources | Optional display metadata, no client-side gameplay authority. |
| Cash | OPX Core account, separate from inventory | Preserve accounting; LightRP physical cash semantics are not an automatic migration. |

Baseline evidence: README.md, client/modules/grid.lua, client/modules/layout.lua, ui/inventory.rml. Further server/module audit and runtime tests are required.

## Implementation phases

1. Asset spike: use original atlas descriptor + PNG exported from the local game; explicit mapping from KR item ID to atlas part. Validate at least one item locally, audit missing/ambiguous parts, choose image size and confirm NativeUI supports the chosen resource-local path. Keep existing pictograms as fallback. No native RTTI/debug dependency.
2. Low-risk UX: search, accessible contextual actions and quantity controls against existing OPX actions, EN/ES, retain sort/drag/preferences. Preserve existing behavior and local slot identities.
3. Authoritative model: audit persistence, stack semantics, concurrent operations and exports; design changes and migration/rollback before implementing split/merge or cross-container drag.
4. Integrations: hotbar, clothing, ground, vehicles and armament based on actual Open77/OPX APIs. Confirm gameplay decisions with user, including cash, recoverable ground items and clothing.
5. Regression: existing saves, reconnect, two clients, stash permissions/range, inventory capacity, stale requests, duplicates, disconnect/restart, item registration, weapon ammo, visual sizing and localization.

## Initial implementation

A standalone offline atlas-cropping utility is now committed at `tools/crop_item_icons.py`, with eight synthetic tests in `tools/tests/test_crop_item_icons.py`. It consumes WolvenKit-exported JSON and PNG, not a live game API. It uses explicit item-ID/part mappings, rejects ambiguous/missing parts and invalid UVs, emits transparent PNG files, and refuses to overwrite output. Tests are committed but have not been executed in this environment. Real game extraction and NativeUI integration are not yet verified. No changes to runtime or assets at this stage.

WolvenKit extraction reference (validate CLI version on the local machine):
- Extract matching item_icons<N>.inkatlas and item_icons<N>.xbm from the installed game's archive/pc/content and archive/pc/ep1.
- Serialize .inkatlas via WolvenKit convert serialize and export corresponding .xbm to PNG with export --uext png.
- Atlas root: Data.RootChunk.slots.Elements[0]; texture.DepotPath.$value identifies the matching texture; parts[].partName.$value and clippingRectInUVCoords identify the region.
- Do not assume KR item IDs match game record or atlas part names. Establish mappings explicitly.

## Acceptance and handoff

No merge until user reviews and runs local tests. Keep main untouched. Prefer small commits and document verified results vs hypotheses. If local game binaries/API access is needed, request exact evidence from user; never report tests not run. Preserve server authority and compatibility with opx_core provider exports/events, opx_inventories and third-party item registration. No new dependency or schema change in this initial stage.

### Run the initial spike locally

Install Pillow in a Python virtual environment, then run the synthetic tests from the repository root:

```bash
python -m pip install Pillow
python -m unittest discover -s tools/tests -p 'test_*.py'
```

After extracting and exporting a matching atlas and texture with WolvenKit, create a JSON mapping in a scratch directory: each key is an actual registered KR item ID and each value is an exact partName from that atlas. Do not guess the part names. Run:

```bash
python tools/crop_item_icons.py --atlas /path/to/item_icons1.inkatlas.json --texture /path/to/item_icons1.png --mapping /path/to/mapping.json --output /path/to/scratch/icons
```

The example paths are placeholders; use actual exported filenames. This tool crops one atlas per invocation, keeps the original crop resolution/alpha, and refuses missing/ambiguous parts and existing output. An interrupted write can leave partial output; rerun in a new scratch directory. Nothing is automatically copied into the resource or distributed.

## 2026-12-03 — NativeUI image integration (experimental)

Implemented an opt-in local PNG path in Config.itemArt (false by default). The OPX adapter carries the registered item ID to the presentation row; the grid resolves only ui/item-icons/<item_id>.png using LoadResourceFile, validates the PNG signature and caches existence for the resource lifetime. Unconfigured, absent, unsafe or non-PNG files use the existing SVG pictogram. No arbitrary metadata paths, remote image requests, game API changes or new runtime dependencies. The file signature is not a complete decoder validation.

Slots, selected-item details and drag preview now support NativeUI img bindings. Evidence for the approach: LightRP's [Native HUD RML](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/ui/native/hud.rml), [HUD Lua](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/client/native/hud.lua) and [HUD RCSS](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/ui/native/hud.rcss). KR's own build is older than the reference may require; test its actual client. Added two mocked grid specs, not executed here. No actual game artwork bundled.

### Local smoke test (development server only)
1. Checkout enhancement/inventory in the standalone resource; verify the existing provider configuration and backup the test data.
2. Run Python synthetic tests and Lua Busted tests. Extract and crop a known actual game icon or use a self-created transparent PNG for the initial UI test. Do not distribute third-party art without checking rights.
3. Put that PNG in ui/item-icons/water.png (or use an exact registered item ID). The new manifest glob includes PNG files.
4. Change Config.itemArt to true; restart/reconnect so the new resource manifest and cached file lookups are refreshed.
5. With water and an item without art in the pockets, inspect both slots, details and drag previews. Confirm layout, colors, image sizing, vector fallback, pointer events, swapping, sort and actions. Repeat with the option false.
6. If the PNG fails to load despite passing the signature check, collect Open77 client logs and actual resource cache/manifest paths; do not assume decoder support or permissions. The option can be disabled immediately. A game-side decoding error is not currently detectable in the mocked model, so a file that passes the signature but fails decoding may show blank art.

Current blocker: this environment has no game installation, no standard Lua/Busted executable, and direct GitHub cloning failed due to DNS; real extraction and rendering remain unverified. Existing vector markup now has an additional wrapper for conditional rendering, so validate the default layout too. No changes to server data or actions.

## 2026-12-03 — Search and contextual shortcuts

Implemented a NativeUI text input and clear control using the existing blue palette and EN/ES translations. Search is client-side only: it matches the localized label and registered item ID, case-insensitively with Spanish accent folding. It filters visible rows without persisting a different slot layout or changing capacity/weight. A filtered view disables item dragging to avoid hidden targets; clear restores the full grid. Selection moves to a matching row, or becomes empty when nothing matches. Search resets on close/character change and survives updates of the same open inventory.

Right-click selects the clicked item and its existing contextual action panel; this is not a separate popup menu. Left double-click requests equip for an unequipped weapon, or use for a usable non-equipped item. No shortcut destroys, gives or unequips an item. A short 350 ms local guard limits repeated shortcut requests; server validation is unchanged. Existing buttons, quantity dialogs, confirmation for destroy and nearby-player selection remain intact. Inventory toggle is suppressed while search has focus so typing I does not close it; Escape or the close button remain available.

API reference: [Open77 NativeUI documents, data and events](https://open2077.net/docs/native-ui-documents) describes text-control bindings, delegated change/focus/blur/dblclick handlers and mouse button values. Exact support in the deployed client build still needs in-game confirmation.

Validation: added three mocked grid specs (search and preserved positions; keyboard focus; contextual shortcuts and repeat guard). Static inspection confirmed both locale JSONs parse and have matching keys and no unexpected control characters in grid.lua. Lua/Busted is not installed in this environment; no automated Lua suite or in-game run was executed.

### Additional local regression
- Open the inventory, type a localized label such as cafe/café and an item ID; test empty results, literal punctuation, clearing, sorting while filtered and updating a stack while the filter is active.
- Type i in the field, confirm the window remains open; Escape and the close button should close it; reopen and confirm the filter is reset.
- Verify right-click selects the item; double-click water requests use once, double-click an unequipped weapon requests equip, and double-click an inert item or equipped weapon does nothing. Check server responses and existing buttons. Test drag/sort outside search, and verify positions after reconnect.
- Existing drop is destructive (not a recoverable world item). Do not change this without a separate ground inventory implementation.
- Still pending: native quantity controls/context popup if wanted, server-backed stacks and secondary inventories, hotbar and wardrobe, real item image extraction and all runtime validation.
