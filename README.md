# NetNavi Legends 3D

A Mega Man Battle Network–inspired 3D game and PET Personal Assistant built with **Flutter 3.50.2**, **Dart 3.14.2**, **`flutter_scene` 0.24.6**, and **`material_ui`**.

**Live WebGL2 Playable Demo:** https://abdallahshaban557.github.io/netnavi_legends/

## Features
- **3D Procedural Articulated NetNavis (`flutter_scene` PBR + HDR Bloom)**: Real-time customizable 3D NetNavis rendered with `PhysicallyBasedMaterial`, ACES tone mapping, bloom, and articulated animations.
- **Navi Lab 3D (Character Creator)**:
  - Customize **Helmet/Crest**, **Chassis Frame**, **Arm Weapon Rig**, **Back Module**, **Elemental Affinity**, **Primary/Trim/HDR Glow Colors**, and **PBR Metallic/Roughness**.
  - Choose a **Personality Matrix**, **Signature EX Ability**, allocate 15 **NaviCust Memory Points**, edit your **12-Chip Battle Folder**, and export/import portable `NAVI1:...` **Navi DNA Share Codes**.
- **PET Personal Assistant**:
  - Live 3D animated Navi in your PET terminal with personality-driven chat commands (`add task`, `note`, `focus 25`, `calc`, `analyze build`, `virus scan`, `battle tips`).
  - Real-life **NetOp Missions** (earn Zenny by completing tasks!), **NetLink Focus Sync Timer**, and **Memory Vault Notes**.
- **6×3 Cyber Grid NetBattle Arena & PvP**:
  - Real-time 6×3 grid combat with **Rapid Buster**, **Hold-to-Charge Elemental Shots**, **Custom Gauge & Battle Chip Select** (18 Standard/Mega/Giga chips), `AreaGrab` territory stealing, panel cracking/breaking, and **EX Abilities**.
  - **NetBattle League** (5 rival tiers), **Local 2-Player PvP** (`WASD + Space/E/Q` vs `Arrows + Enter/R-Shift/.`), **Friend Navi DNA Share-Code Battles**, and **Chip Trader Shop**.

## Controls (NetBattle Arena)
| Action | Player 1 (or 1P) | Player 2 (Local 2P PvP) |
| --- | --- | --- |
| Move Grid | `W A S D` (or Arrows in 1P) | `Arrow Keys` |
| Buster / Hold Charge | `Space` (or `J`) | `Enter` |
| Use Next Battle Chip | `E` (or `K`) | `Right Shift` (or `/`) |
| Signature EX Ability | `Q` (or `L`) | `.` |
| Open Custom Chip Screen | `Tab` (or `C`) | — |

## Running Locally
```bash
flutter pub get
flutter run -d chrome                # Web (built-in WebGL2 backend)
flutter run --enable-flutter-gpu     # iOS, Android, macOS, Linux, Windows
```
