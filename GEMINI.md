# NetNavi Legends 3D — Workspace Rules

## Mandatory Performance Regression Testing
- Whenever adding features or modifying code in this repository (especially under `lib/scene/`, `lib/battle/`, `lib/widgets/`, `lib/screens/`, or `lib/models/`), always run the full unit & performance regression test suite before finishing or committing:
  ```bash
  flutter test --platform chrome
  ```
- Confirm all checks in `test/performance_budget_test.dart` pass with zero regressions:
  - Per-character draw-call ceilings across starters and worst-case loadouts
  - Arena & studio draw-call budgets and WebGL2 pass guards (`AO=off`, `contactShadows=off`, `castsShadow=false` on web, `renderScale == 1.0`, `adaptive == false`)
  - 100% VFX geometry caching identity (`BattleVfxBuilder`)
  - 600-frame simulated combat CPU frame-time budget
- Never silence a performance test failure by lowering `renderScale`, enabling `adaptive` downscaling, or raising budget ceilings without explicit user approval.
- Review the printed `NETNAVI PERFORMANCE SCORECARD` after changes and call out any noticeable jump in draw calls or frame times.

## Blender 3D Asset Inventory Workflow
- **Single Unified Master File:** `blender/netnavi_asset_inventory.blend` holds BOTH the entire categorized 3D asset inventory (`01_Characters` through `07_Arena_and_Stages`) AND the live rigged & animated `Aero_Armature` staged on the 1:1 6×3 Cyber Battle Arena with all named NLA Actions (`Idle`, `CombatStance`, `MoveDash`, `BusterAim`, `BusterMove`, `BusterRecoil`, `SwordSlash`, `HitRecoil`, `Victory`, `Defeat`).
- **Blender as Visual & PBR Material Source of Truth:** `blender/netnavi_asset_inventory.blend` uses **`Khronos PBR Neutral`** color management + **`studio.exr` Studio IBL** (matching `flutter_scene`'s `ToneMappingMode.pbrNeutral` + Studio Environment) and authors all PBR roughness, metallic, specular, and textured emission values directly on Blender's materials (`FaceSkin`, `EyeMaterial`, `PrimaryArmor`, `SecondaryTrim`, `SuitStripe`, `GlowCore`, `UndersuitNavy`, `BootSole`, `Inv_*`). Flutter (`NaviMeshBuilder`) must preserve Blender's exported PBR properties instead of hardcoding material overrides in Dart (only tinting color per character profile).
- **Universal Linked Mesh Instancing:** Every repeated or shared 3D component in `blender/netnavi_asset_inventory.blend` (all 14 `Master_Part_*` character faces/helmets/armor/limbs/jetpacks, helmet crests, back modules, arm cuffs, arena panels via `ArenaPanel_Master_Mesh` / `Component_ArenaPanel`, pedestal ticks, crystals, and VFX sub-parts) MUST ALWAYS share a single **Linked Mesh Data-Block** (`obj.data`) with Object-level material overrides (`material_slots[i].link = 'OBJECT'`) so Edit Mode changes to any raw component automatically propagate live to every character, bust, weapon, and stage tile that uses it. Never duplicate unlinked meshes for repeated components.
- Whenever adding or modifying any 3D character, animation, helmet style, back module, arm weapon, projectile, elemental/combat VFX, or stage/arena asset, always ensure it is present in `blender/netnavi_asset_inventory.blend` and exported to `assets/models/*.glb`.
- **Never overwrite manual Blender edits:**
  - Whenever the user edits models OR animations inside `blender/netnavi_asset_inventory.blend`, sync ALL FOUR game GLB packs (`aero_netnavi.glb`, `navi_accessories.glb`, `battle_assets.glb`, `stage_assets.glb`) using the single non-destructive exporter instead of re-running `build_asset_inventory.py`, then press **`r` (Hot Reload)** in `flutter run` — `NaviModelAssets` listens to `flutter_scene`'s `loadScene(..., onReload:)` and swaps live characters, weapons, VFX, animations, and stage meshes in place without restarting:
    ```bash
    python3 tools/blender_bridge/blender_ctl.py exec-file tools/blender_bridge/export_inventory_to_game.py
    ```
    (or headlessly via `/Applications/Blender.app/Contents/MacOS/Blender --background blender/netnavi_asset_inventory.blend --python tools/blender_bridge/export_inventory_to_game.py`).
- Only run `tools/blender_bridge/build_asset_inventory.py` when intentionally rebuilding the generated showroom from Python (and keep `build_asset_inventory.py` updated whenever new scripted assets are added).
