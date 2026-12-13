// Performance regression test suite & terminal scorecard for NetNavi Legends.
//
// Run locally anytime:
//   Web / CI (recommended — tests exact `kIsWeb` GitHub Pages paths, zero shader noise):
//     flutter test --platform chrome test/performance_budget_test.dart
//   Native desktop (Impeller + Flutter GPU):
//     flutter test --enable-impeller --enable-flutter-gpu test/performance_budget_test.dart
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/battle/battle_engine.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/battle_vfx_builder.dart';
import 'package:netnavi_legends/scene/cyber_arena_builder.dart';
import 'package:netnavi_legends/scene/navi_mesh_builder.dart';

void _log(String line) {
  // ignore: avoid_print
  print(line);
}

/// Counts drawable mesh calls (regular [Mesh] + [InstancedMeshComponent])
/// in [node]'s subtree. When [visibleOnly] is true, subtrees rooted at
/// `visible == false` (e.g., hidden charge streaks / barrier dome) are skipped.
int _countDrawCalls(Node node, {bool visibleOnly = false}) {
  if (visibleOnly && !node.visible) return 0;
  var count = 0;
  if (node.mesh != null) count++;
  if (node.getComponent<InstancedMeshComponent>() != null) count++;
  for (final child in node.children) {
    count += _countDrawCalls(child, visibleOnly: visibleOnly);
  }
  return count;
}

/// Counts total active lights attached to [scene].
int _countLights(Scene scene) {
  var count = scene.directionalLight != null ? 1 : 0;
  void walk(Node n) {
    if (n.getComponent<PointLightComponent>() != null) count++;
    if (n.getComponent<RectAreaLightComponent>() != null) count++;
    if (n.getComponent<DirectionalLightComponent>() != null) count++;
    for (final c in n.children) {
      walk(c);
    }
  }

  walk(scene.root);
  return count;
}

/// Collects draw calls attributed to each primary skeleton bone/attachment on [rig].
Map<String, int> _perBoneDrawCalls(NaviRig rig) {
  final boneNames = <Node, String>{
    rig.root: 'root',
    rig.bodyPivot: 'body_pelvis',
    rig.torsoPivot: 'torso',
    rig.headNode: 'head',
    rig.leftArmPivot: 'left_arm',
    rig.leftElbowPivot: 'left_forearm',
    rig.rightArmPivot: 'right_arm',
    rig.rightElbowPivot: 'right_forearm',
    rig.weaponNode: 'weapon_rig',
    rig.leftLegPivot: 'left_thigh',
    rig.leftKneePivot: 'left_shin_boot',
    rig.rightLegPivot: 'right_thigh',
    rig.rightKneePivot: 'right_shin_boot',
    rig.backModuleNode: 'back_module',
    rig.baseRingNode: 'base_ring',
    rig.barrierNode: 'barrier_vfx',
    rig.chargeAuraNode: 'charge_aura_vfx',
    rig.muzzleChargeNode: 'muzzle_charge_vfx',
  };
  final counts = <String, int>{};

  void walk(Node n, String currentBone) {
    final bone = boneNames[n] ?? currentBone;
    var local = 0;
    if (n.mesh != null) local++;
    if (n.getComponent<InstancedMeshComponent>() != null) local++;
    if (local > 0) {
      counts[bone] = (counts[bone] ?? 0) + local;
    }
    for (final child in n.children) {
      walk(child, bone);
    }
  }

  walk(rig.root, 'root');
  return counts;
}

/// Collects every [Geometry] referenced by meshes in [root] in deterministic DFS order.
List<Geometry> _collectGeometries(Node root) {
  final geos = <Geometry>[];
  void walk(Node n) {
    final mesh = n.mesh;
    if (mesh != null) {
      for (final p in mesh.primitives) {
        geos.add(p.geometry);
      }
    }
    for (final child in n.children) {
      walk(child);
    }
  }

  walk(root);
  return geos;
}

class _ScorecardData {
  final Map<String, ({int total, int active})> starterDraws = {};
  String worstComboLabel = '';
  int worstComboTotalDraws = 0;
  int worstComboActiveDraws = 0;
  int maxCharBudget = 0;
  int maxActiveCharBudget = 0;
  List<MapEntry<String, int>> topBones = [];

  int arenaDraws = 0;
  int arenaLights = 0;
  int studioDraws = 0;
  int studioLights = 0;
  double panelDirty10kMs = 0.0;

  int vfxBuildersChecked = 0;
  int vfxGeometriesChecked = 0;

  double combatAvgMs = 0.0;
  double combatP95Ms = 0.0;
  double combatMaxMs = 0.0;
  bool deletionTriggered = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final scorecard = _ScorecardData();

  group('NetNavi Legends Performance Regression Suite', () {
    test('A. Character draw-call & per-bone hotspot budget', () {
      const int charDrawBudget = 84;
      const int activeCharDrawBudget = 65;
      scorecard.maxCharBudget = charDrawBudget;
      scorecard.maxActiveCharBudget = activeCharDrawBudget;

      // 1. Measure all 3 starter NetNavis
      final starters = NetNaviProfile.defaultRoster();
      for (final profile in starters) {
        final rig = NaviMeshBuilder.build(profile);
        rig.animate(time: 0.1, dt: 1 / 60);
        final total = _countDrawCalls(rig.root);
        final active = _countDrawCalls(rig.root, visibleOnly: true);
        scorecard.starterDraws[profile.name] = (total: total, active: active);
        expect(
          total,
          lessThanOrEqualTo(charDrawBudget),
          reason: '${profile.name} exceeded total draw-call budget ($total > $charDrawBudget)',
        );
        expect(
          active,
          lessThanOrEqualTo(activeCharDrawBudget),
          reason: '${profile.name} exceeded active draw-call budget ($active > $activeCharDrawBudget)',
        );
      }

      // 2. Sweep every HelmetStyle, ChassisStyle, WeaponStyle, BackModuleStyle
      final base = NetNaviProfile.defaultStarter();

      HelmetStyle heaviestHelmet = HelmetStyle.values.first;
      var maxHelmetDraws = -1;
      for (final h in HelmetStyle.values) {
        final d = _countDrawCalls(NaviMeshBuilder.build(base.copyWith(helmet: h)).root);
        if (d > maxHelmetDraws) {
          maxHelmetDraws = d;
          heaviestHelmet = h;
        }
        expect(d, lessThanOrEqualTo(charDrawBudget), reason: 'Helmet $h exceeded budget');
      }

      ChassisStyle heaviestChassis = ChassisStyle.values.first;
      var maxChassisDraws = -1;
      for (final c in ChassisStyle.values) {
        final d = _countDrawCalls(NaviMeshBuilder.build(base.copyWith(chassis: c)).root);
        if (d > maxChassisDraws) {
          maxChassisDraws = d;
          heaviestChassis = c;
        }
        expect(d, lessThanOrEqualTo(charDrawBudget), reason: 'Chassis $c exceeded budget');
      }

      WeaponStyle heaviestWeapon = WeaponStyle.values.first;
      var maxWeaponDraws = -1;
      for (final w in WeaponStyle.values) {
        final d = _countDrawCalls(NaviMeshBuilder.build(base.copyWith(weapon: w)).root);
        if (d > maxWeaponDraws) {
          maxWeaponDraws = d;
          heaviestWeapon = w;
        }
        expect(d, lessThanOrEqualTo(charDrawBudget), reason: 'Weapon $w exceeded budget');
      }

      BackModuleStyle heaviestBack = BackModuleStyle.values.first;
      var maxBackDraws = -1;
      for (final b in BackModuleStyle.values) {
        final d = _countDrawCalls(NaviMeshBuilder.build(base.copyWith(backModule: b)).root);
        if (d > maxBackDraws) {
          maxBackDraws = d;
          heaviestBack = b;
        }
        expect(d, lessThanOrEqualTo(charDrawBudget), reason: 'BackModule $b exceeded budget');
      }

      // 3. Build exact worst-case combination and inspect per-bone hotspots
      final worstProfile = base.copyWith(
        helmet: heaviestHelmet,
        chassis: heaviestChassis,
        weapon: heaviestWeapon,
        backModule: heaviestBack,
      );
      final worstRig = NaviMeshBuilder.build(worstProfile);
      worstRig.animate(time: 0.1, dt: 1 / 60);
      final worstTotal = _countDrawCalls(worstRig.root);
      final worstActive = _countDrawCalls(worstRig.root, visibleOnly: true);
      scorecard.worstComboLabel =
          '${heaviestHelmet.name} + ${heaviestChassis.name} + '
          '${heaviestWeapon.name} + ${heaviestBack.name}';
      scorecard.worstComboTotalDraws = worstTotal;
      scorecard.worstComboActiveDraws = worstActive;

      final boneCounts = _perBoneDrawCalls(worstRig).entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      scorecard.topBones = boneCounts.take(5).toList();

      expect(
        worstTotal,
        lessThanOrEqualTo(charDrawBudget),
        reason: 'Worst-case loadout (${scorecard.worstComboLabel}) exceeded budget '
            '($worstTotal > $charDrawBudget)',
      );
      expect(
        worstActive,
        lessThanOrEqualTo(activeCharDrawBudget),
        reason: 'Worst-case active draws exceeded budget ($worstActive > $activeCharDrawBudget)',
      );
    });

    test('B. Arena & Studio scene budgets, render-pass guards & panel dirty check', () {
      const int arenaDrawBudget = 60;
      const int studioDrawBudget = 16;

      // CyberArenaStage
      final arenaScene = Scene();
      final arena = CyberArenaStage.attachTo(arenaScene);
      scorecard.arenaDraws = _countDrawCalls(arenaScene.root);
      scorecard.arenaLights = _countLights(arenaScene);

      expect(scorecard.arenaDraws, lessThanOrEqualTo(arenaDrawBudget));
      expect(arenaScene.environmentSettings.ambientOcclusionEnabled, isFalse);
      expect(arenaScene.directionalLight?.contactShadows ?? false, isFalse);
      if (kIsWeb) {
        expect(arenaScene.directionalLight?.castsShadow ?? false, isFalse);
      }
      expect(arenaScene.renderScale, equals(1.0));
      expect(arenaScene.renderQuality.adaptive, isFalse);

      // Benchmark 10,000 unchanged ArenaPanelVisual.applyVisual calls
      final panel = arena.panels[1][1];
      panel.applyVisual(
        isPlayerSide: true,
        state: PanelState.normal,
        warningIntensity: 0.0,
      );
      final sw = Stopwatch()..start();
      for (var i = 0; i < 10000; i++) {
        panel.applyVisual(
          isPlayerSide: true,
          state: PanelState.normal,
          warningIntensity: 0.0,
        );
      }
      sw.stop();
      scorecard.panelDirty10kMs = sw.elapsedMicroseconds / 1000.0;
      expect(
        scorecard.panelDirty10kMs,
        lessThan(50.0),
        reason: '10k unchanged applyVisual calls took ${scorecard.panelDirty10kMs.toStringAsFixed(2)}ms',
      );

      // NaviStudioStage
      final studioScene = Scene();
      NaviStudioStage.attachTo(studioScene, const Color(0xFF00F0D0));
      scorecard.studioDraws = _countDrawCalls(studioScene.root);
      scorecard.studioLights = _countLights(studioScene);

      expect(scorecard.studioDraws, lessThanOrEqualTo(studioDrawBudget));
      if (kIsWeb) {
        expect(studioScene.environmentSettings.ambientOcclusionEnabled, isFalse);
        expect(studioScene.directionalLight?.castsShadow ?? false, isFalse);
        expect(studioScene.directionalLight?.contactShadows ?? false, isFalse);
      }
      expect(studioScene.renderScale, equals(1.0));
      expect(studioScene.renderQuality.adaptive, isFalse);
    });

    test('C. VFX geometry caching identity check (zero mid-fight re-triangulation)', () {
      const cyan = Color(0xFF00E5FF);
      const orange = Color(0xFFFF9100);
      const magenta = Color(0xFFE040FB);
      const yellow = Color(0xFFFFEA00);

      final builders = <String, Node Function()>{
        'buildBusterShot(tap)': () => BattleVfxBuilder.buildBusterShot(cyan, dir: 1, charged: false),
        'buildBusterShot(charged)': () => BattleVfxBuilder.buildBusterShot(cyan, dir: 1, charged: true),
        'buildBusterShot(overdrive)': () =>
            BattleVfxBuilder.buildBusterShot(cyan, dir: 1, charged: true, overdrive: true),
        'buildArmCannonOverlay(normal)': () =>
            BattleVfxBuilder.buildArmCannonOverlay(orange, heavy: false),
        'buildArmCannonOverlay(heavy)': () =>
            BattleVfxBuilder.buildArmCannonOverlay(orange, heavy: true),
        'buildArmSwordOverlay': () => BattleVfxBuilder.buildArmSwordOverlay(cyan, length: 1.05),
        'buildArmLaserEmitterOverlay': () => BattleVfxBuilder.buildArmLaserEmitterOverlay(magenta),
        'buildDeletionBubble(normal)': () =>
            BattleVfxBuilder.buildDeletionBubble(cyan, radius: 0.16, whiteHot: false),
        'buildDeletionBubble(whiteHot)': () =>
            BattleVfxBuilder.buildDeletionBubble(cyan, radius: 0.16, whiteHot: true),
        'buildTileImpactFlare': () => BattleVfxBuilder.buildTileImpactFlare(cyan),
        'buildCannonShell(normal)': () =>
            BattleVfxBuilder.buildCannonShell(orange, heavy: false, dir: 1),
        'buildCannonShell(heavy)': () =>
            BattleVfxBuilder.buildCannonShell(orange, heavy: true, dir: 1),
        'buildSlashCrescent': () =>
            BattleVfxBuilder.buildSlashCrescent(cyan, dir: 1, scale: 1.3, cross: true),
        'buildFireTower': () => BattleVfxBuilder.buildFireTower(),
        'buildAquaWave': () => BattleVfxBuilder.buildAquaWave(dir: 1),
        'buildAirHocDisc': () => BattleVfxBuilder.buildAirHocDisc(),
        'buildLightningBolt': () => BattleVfxBuilder.buildLightningBolt(yellow),
        'buildWoodTornado': () => BattleVfxBuilder.buildWoodTornado(),
        'buildCrackerBomb': () => BattleVfxBuilder.buildCrackerBomb(),
        'buildMeteor': () => BattleVfxBuilder.buildMeteor(),
        'buildNeoLaserBeam': () => BattleVfxBuilder.buildNeoLaserBeam(magenta, dir: 1),
        'buildAreaGrabSpear': () => BattleVfxBuilder.buildAreaGrabSpear(cyan),
      };

      var totalGeosVerified = 0;
      for (final entry in builders.entries) {
        final geosA = _collectGeometries(entry.value());
        final geosB = _collectGeometries(entry.value());
        expect(geosA, isNotEmpty, reason: '${entry.key} produced zero geometries');
        expect(geosB.length, equals(geosA.length), reason: '${entry.key} geometry count mismatch');
        for (var i = 0; i < geosA.length; i++) {
          expect(
            identical(geosA[i], geosB[i]),
            isTrue,
            reason: '${entry.key} geometry[$i] was NOT cached across invocations!',
          );
        }
        totalGeosVerified += geosA.length;
      }

      scorecard.vfxBuildersChecked = builders.length;
      scorecard.vfxGeometriesChecked = totalGeosVerified;
    });

    test('D. 600-frame active combat tick CPU benchmark (with KO deletion bubbles)', () {
      final scene = Scene();
      final stage = CyberArenaStage.attachTo(scene);
      final roster = NetNaviProfile.defaultRoster();
      final engine = NetBattleEngine(
        scene: scene,
        stage: stage,
        player1Profile: roster[0], // Aero.EXE
        player2Profile: roster[1], // Crimson.EXE
        isLocalPvp: false,
        aiDifficulty: 3,
      );

      // Verify match starts paused for Opening Chip Select with Custom Gauge at 0%
      expect(engine.paused, isTrue);
      expect(engine.awaitingOpeningChips, isTrue);
      expect(engine.customGauge, equals(0.0));
      expect(engine.p1.chipQueue, isEmpty);
      expect(engine.customHand, isNotEmpty);

      // Confirm opening chips to start the match cleanly with Custom Gauge still at 0%
      final openingPicks = engine.customHand.take(3).toList();
      engine.confirmSelectedChips(openingPicks);
      expect(engine.paused, isFalse);
      expect(engine.awaitingOpeningChips, isFalse);
      expect(engine.customGauge, equals(0.0));
      expect(engine.p1.chipQueue.length, equals(openingPicks.length));

      const totalFrames = 600;
      const dt = 1.0 / 60.0;
      final frameUs = List<int>.filled(totalFrames, 0);
      final allChips = BattleChipCatalog.all;
      var chipIdx = 0;

      // Warm up 5 frames before measuring to exclude one-time Dart JIT / lazy static init
      for (var w = 0; w < 5; w++) {
        engine.update(dt);
      }

      final sw = Stopwatch();
      for (var f = 0; f < totalFrames; f++) {
        // Scripted active combat inputs across the 10-second loop
        if (!engine.battleOver) {
          if (f % 24 == 0) {
            final step = (f ~/ 24) % 4;
            switch (step) {
              case 0:
                engine.moveFighter(engine.p1, 1, 0);
              case 1:
                engine.moveFighter(engine.p1, 0, 1);
              case 2:
                engine.moveFighter(engine.p1, -1, 0);
              case 3:
                engine.moveFighter(engine.p1, 0, -1);
            }
          }
          if (f % 30 == 5) {
            engine.setCharging(engine.p1, true);
          } else if (f % 30 == 25) {
            engine.setCharging(engine.p1, false);
          }
          if (f % 45 == 12) {
            if (engine.p1.chipQueue.isEmpty) {
              engine.p1.chipQueue.add(allChips[chipIdx % allChips.length]);
              chipIdx++;
            }
            engine.useNextChip(engine.p1);
          }
          if (f == 180) {
            engine.p1.exGauge = 1.0;
            engine.useExAbility(engine.p1);
          }
          // Trigger KO deletion sequence around frame 460 so final ~140 frames
          // exercise the full 360-degree deletion bubble climax & dissipation!
          if (f == 460) {
            engine.p2.hp = 1;
            engine.p2.barrierHp = 0;
            engine.p2.reflectorTimer = 0.0;
            engine.p1.chipQueue.insert(0, BattleChipCatalog.byId('elec_pulse'));
            engine.useNextChip(engine.p1);
          }
        }

        sw
          ..reset()
          ..start();
        engine.update(dt);
        sw.stop();
        frameUs[f] = sw.elapsedMicroseconds;
      }

      final sortedUs = List<int>.from(frameUs)..sort();
      final sumUs = frameUs.fold<int>(0, (a, b) => a + b);
      final avgMs = (sumUs / totalFrames) / 1000.0;
      final p95Ms = sortedUs[(totalFrames * 0.95).floor().clamp(0, totalFrames - 1)] / 1000.0;
      final maxMs = sortedUs.last / 1000.0;

      scorecard.combatAvgMs = avgMs;
      scorecard.combatP95Ms = p95Ms;
      scorecard.combatMaxMs = maxMs;
      scorecard.deletionTriggered = engine.battleOver && engine.isDeathSequenceFinished;

      expect(
        engine.battleOver,
        isTrue,
        reason: 'Benchmark should trigger KO deletion sequence within 600 frames',
      );
      expect(
        engine.isDeathSequenceFinished,
        isTrue,
        reason: '1.85s deletion bubble sequence should finish within remaining frames',
      );
      expect(
        avgMs,
        lessThan(3.5),
        reason: '600-frame combat average (${avgMs.toStringAsFixed(3)} ms/frame) exceeded 3.5 ms budget',
      );
    });

    tearDownAll(() {
      _log('');
      _log('=== NETNAVI PERFORMANCE SCORECARD (${kIsWeb ? 'Web/kIsWeb' : 'Native'}) ===');
      _log('[Character Draw Calls] (total <= ${scorecard.maxCharBudget}, active-idle <= ${scorecard.maxActiveCharBudget})');
      for (final e in scorecard.starterDraws.entries) {
        _log('  - ${e.key}: ${e.value.total} total (${e.value.active} active-idle)');
      }
      _log('  - Worst-case combo (${scorecard.worstComboLabel}): ${scorecard.worstComboTotalDraws} total (${scorecard.worstComboActiveDraws} active-idle)');
      _log('  - Top 5 heaviest bones (worst-case):');
      for (final b in scorecard.topBones) {
        _log('      * ${b.key}: ${b.value}');
      }
      _log('[Scene Budgets & Pass Guards]');
      _log('  - CyberArenaStage: ${scorecard.arenaDraws} draw calls (<= 60), ${scorecard.arenaLights} lights, AO=off, contactShadows=off, renderScale=1.0, adaptive=off');
      _log('  - NaviStudioStage: ${scorecard.studioDraws} draw calls (<= 16), ${scorecard.studioLights} lights, renderScale=1.0, adaptive=off');
      _log('  - Panel dirty-check (10,000 unchanged calls): ${scorecard.panelDirty10kMs.toStringAsFixed(2)} ms (< 50 ms)');
      _log('[VFX Geometry Caching]');
      _log('  - Verified ${scorecard.vfxBuildersChecked} builders / ${scorecard.vfxGeometriesChecked} geometries: 100% identical cached references');
      _log('[600-Frame Combat CPU Benchmark (10s @ 60Hz + KO Deletion)]');
      _log('  - avg: ${scorecard.combatAvgMs.toStringAsFixed(3)} ms/frame (< 3.500 ms)');
      _log('  - p95: ${scorecard.combatP95Ms.toStringAsFixed(3)} ms/frame');
      _log('  - max: ${scorecard.combatMaxMs.toStringAsFixed(3)} ms/frame');
      _log('  - KO 360° deletion sequence completed: ${scorecard.deletionTriggered}');
      _log('=====================================');
      _log('');
    });
  });
}
