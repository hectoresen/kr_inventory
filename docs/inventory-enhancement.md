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
