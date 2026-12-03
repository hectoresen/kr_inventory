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

## 2026-12-03 — Stash grid, quick slots and stack-model spike

### Implemented (not game-validated)

- `Config.visualStash = false` by default. The optional NativeUI stash has two scrollable columns for pockets and the current stash, independent item identities, summaries and quantity controls (one, half, all, plus/minus). Existing `put` / `take` actions still use the same server checks and persistence. Requests may include an optional requestId; the server returns a correlated result after its snapshot. An unrelated snapshot or result does not unblock a pending transfer. Timeout leaves the transfer disabled; no automatic resend. This is request correlation, NOT server-side idempotency or a durable transaction. A fifth, optional initial flag distinguishes opening from refresh so late refreshes do not reopen the experimental UI. Original menu is retained as fallback.
- `Config.hotbar = false` by default. Five configurable assignments inside the open inventory, stored by citizen ID in local KVP, based on stack/item identity or exact instance ID rather than visual slot position. A slot assignment does not reserve items; missing items cannot be activated. Equip/use uses the existing adapter and a repeat guard. No global key mappings, no HUD or in-world activation yet: those require conflict checks with vanilla weapon actions, OPX menus, chat and character creator. Assignment persistence is local, not cross-device.
- Item art now tries `Open77.resource.readFile` (already used by the locale module) before the alternate resource loader. PNG existence/signature is not proof of successful decoding.
- `tools/prototypes/stack_partitions.lua` and its Busted spec model stable partition IDs, conservation, split slot cost, full/partial merge and invalid input. Prototype deliberately not in the resource manifest. Verified the exact Git blob `acdd1c0c3320315846e728bd507d45f8e44a9499` with direct smoke assertions against system Lua 5.4: split/merge, conservation and rejection passed. This is not a full Busted run. Stash and hotbar specs are committed, not executed; tests/syntax_spec.lua includes the new stash module.

## Remaining work — architecture and local-agent handoff

Upstream reference snapshot remains `9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc`. Do not transplant LightRP's gamemode or adopt its React appearance. The user explicitly prohibits GitHub Actions, CI/workflows and automated PRs; run tests manually. No merge, no deployment and no changes to the Kiroshi server's resource pin unless authorized.

### 1. Real split/merge and persistence

KR storage currently encodes { stacks: { [item]: count }, instances: { [id]: { item, meta } } }. Inv.StackOf / CountOf, Fits, UsedSlots, Pick, detach/attach, Add/Remove/Move, Rows, counts events, catalogue, starter kit and ammo consumption all depend on that structure. LightRP uses addressable server slots; see [server/modules/inventory.lua](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/server/modules/inventory.lua), notably place, takeFromSlot and Inv.move. Do not represent a split only visually.

Proposed, not approved migration: versioned partition metadata per item alongside the existing aggregate, with server-generated stable IDs. Validate sum of partitions == aggregate; derive slot usage from partitions plus instances; preserve item-wide maxStack semantics (confirm with user if they want a different rule). Old containers lazily produce one partition per nonzero aggregate; keep unknown item data intact. Decide whether to persist explicit positions separately or defer that. Every writer must update both models or use one canonical model and derive the old exports. Validate and reserve destinations before moving; no client-generated authoritative IDs. Legacy exports continue returning aggregate counts; new split/merge actions require exact stack ID, bounded count and session/ownership validation. Update old key adapter and hotbar mapping. Do not enable until reversible migration and rollback on a DB copy are tested, including old rows, invalid rows, ammo burn, unique metadata, full inventory, concurrent transfers, resource restart, crash boundaries and two viewers. Current delayed independent container saves are not an atomic DB transaction across both inventories; address crash consistency before promising durable ground/vehicle transfers.

### 2. Global quickbar / HUD

References: [server hotbar](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/server/modules/hotbar.lua), [client hotbar](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/client/core/hotbar.lua). LightRP validates active character and alive phase and pushes snapshots. Confirm actual OPX lifecycle, HUD ownership, focus/menu checks and keybindings. Do not reuse stale UI rows while closed. Design server-resolved activation (fresh authoritative pockets) and explicit acknowledgement; test switching characters, typing, pause, weapons, death, cooldown, unloaded character, disconnect. Preserve existing weapons assignments. Decide whether slots must persist cross-device and whether they refer to a physical slot or item ID. Current local assignments are intentionally limited.

### 3. Clothing, worn panel and outfits

[LightRP clothing module](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/server/modules/clothing.lua) uses open77_appearance exports, asynchronous appearance commit handling, outfit-layer persistence, own character/database abstractions, capacity-aware swaps and use handlers. Audit Kiroshi character creator / biometric and OPX lifecycle before creating a second appearance writer. Inventory garments/outfits should be unique records with server-validated garment/body compatibility and allowed slot; never treat client-sent native records as trusted. Equip/unequip must reserve inventory space, await appearance commit, reconcile failures/timeouts and avoid duplicate or lost clothes. Outfit composition, hide/show layers and rollback need a durable owner and a policy for existing character appearances. Verify exact API availability and test locally with two characters, reconnect and failed appearance update. Use original wardrobe atlas only after verifying asset rights; no image download from arbitrary metadata.

### 4. Ground and vehicle inventories

[LightRP server inventory](https://github.com/Open2077/light-rp/blob/9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc/resources/gamemodes/op77_lightrp/server/modules/inventory.lua): drops are registered world piles with interaction points, trunk IDs use vehicle network ID for temporary cars and durable ownership ID for personal cars; checks proximity, lock state and revokes viewers when locked/despawned. Uses Open77.vehicles.closest/openDoor and own vehicle/interaction modules. Audit exact Open77 build and Kiroshi vehicle keys, ownership, routing bucket and world APIs. Keep separate server-owned provider types (stash, ground pile, trunk), share a transfer service only after enforcing access per operation. Never let a client invent a stash name or coordinates to gain access. Recoverable ground drop is a distinct action from existing irreversible destroy; confirm desired TTL, restart persistence, world marker behavior and cleanup. Trunks require lock/ownership and range checks at both opening and mutation, including after yields; stable IDs for owned vehicles; close sessions when access is revoked. Existing Stash.near returns true when position is unavailable (legacy fail-open); do not copy this into new providers. Current close event is unscoped; strengthen with session identity and check stale close/open race, late acknowledgments, and movement during async weapon unequip. Correlation IDs are not an anti-replay or durable deduplication mechanism. These security/correctness gaps need local regression and cannot be represented as fixed. Do not assume external integrations exist.

### 5. Armament and item effects

Audit actual installed open77_weapons, opx_weapons, opx_needs and opx_medical. Existing server/weapons.lua owns weapon instance serials, equipped slots, magazine ammo and synchronization. Preserve that ownership, prevent client-side ammo authority, avoid duplicate weapon equip and preserve serial/ammo when transferring. Compare LightRP inventory's applyUse and hotbar, and locate exact weapon/consumable modules from its manifest; no assumed exports. Need actual native records, reserve/ammo handling, available reload events, grenades support, item metadata/effects and UI semantics. Add read-only ammo/weapon/effects view from verified server/catalogue metadata; no new damage or consumption semantics without testing.

### Manual validation and order of operations for next agent

1. Checkout enhancement/inventory, inspect git status and diff against main; no workflows/CI/PR/merge. Check actual runtime resource and dependency versions; do not modify unrelated resources.
2. Run python -m unittest discover -s tools/tests -p 'test_*.py' and busted tests locally. Fix failures before expanding; validate RML and RCSS in game. Test default flags and all experimental flags independently. Direct clone in this environment failed DNS; full repo test suite not run here.
3. Extract one original game atlas and icon; map exact item ID, confirm PNG and vector fallback in slots/detail/drag. Confirm search events, mouse button values and keyboard focus with actual runtime.
4. Test stash UI: one/half/all, unique instance, simultaneous viewers, server refusal, timeout, close/reopen, wrong result token, character switch, pause, lock/range and insufficient capacity. Compare quantities and DB after reconnect. Test original menu fallback; do not turn experimental flags on in production.
5. Test quickbar 1–5 while open, persistence per character, missing item and guard. Then design/implement full in-world quickbar after checking input conflicts and lifecycle.
6. Implement remaining stacks, wardrobe, ground, trunks and armament in small commits after confirming assumptions and migration decisions with the user. Do not claim parity until tested end to end. Preserve blue layout, OPX contracts and database data. No CI or auto PR.

The current branch is a WIP handoff, not a production-ready release. The highest-priority blocker is the actual game/runtime/database test environment, not GitHub write access. Do not merge.
