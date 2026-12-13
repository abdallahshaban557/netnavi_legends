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
