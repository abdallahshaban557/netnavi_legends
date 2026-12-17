import 'dart:math' as math;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';
import 'package:netnavi_legends/scene/battle_vfx_builder.dart';
import 'package:netnavi_legends/scene/cyber_arena_builder.dart';
import 'package:netnavi_legends/scene/navi_mesh_builder.dart';

class CombatPopup {
  CombatPopup({
    required this.id,
    required this.text,
    required this.color,
    required this.isLeftSide,
    this.age = 0.0,
  });

  final int id;
  final String text;
  final Color color;
  final bool isLeftSide;
  double age;
}

class FighterState {
  FighterState({
    required this.profile,
    required this.isPlayer1,
    required this.row,
    required this.col,
    required this.rig,
  })  : hp = profile.stats.maxHp,
        maxHp = profile.stats.maxHp,
        visualX = CyberArenaStage.colToX(col),
        visualZ = CyberArenaStage.rowToZ(row),
        moveStartX = CyberArenaStage.colToX(col),
        moveStartZ = CyberArenaStage.rowToZ(row);

  final NetNaviProfile profile;
  final bool isPlayer1;
  NaviRig rig;

  int row;
  int col;
  double visualX;
  double visualZ;
  double velX = 0.0;
  double velZ = 0.0;
  double moveStartX;
  double moveStartZ;
  double moveProgress = 1.0;
  double moveDuration = 0.15;
  double moveDash = 0.0;
  double dashDirX = 0.0;
  double dashForward = 0.0;
  double dashLateral = 0.0;
  double landSquash = 0.0;

  int hp;
  final int maxHp;
  int barrierHp = 0;
  double barrierTimer = 0.0;
  double reflectorTimer = 0.0;
  double stunTimer = 0.0;
  double invulnTimer = 0.0;

  double moveCooldown = 0.0;
  double busterCooldown = 0.0;
  double busterRecoil = 0.0;
  double swordSwing = 0.0;
  double hitFlash = 0.0;

  bool charging = false;
  double chargeTime = 0.0;
  double exGauge = 0.35; // 0..1

  double deletionTime = 0.0;
  double deletionBubbleAccum = 0.0;
  double deletionAngle = 0.0;
  bool deletionBurstDone = false;

  final List<BattleChip> chipQueue = [];
  final List<BattleChip> drawPile = [];

  double get chargeRatio =>
      (chargeTime / profile.stats.chargeDuration).clamp(0.0, 1.0);
  bool get isDefeated => hp <= 0;
}

class _BattleProjectile {
  _BattleProjectile({
    required this.node,
    required this.fromPlayer1,
    required this.row,
    required this.x,
    required this.z,
    required this.vx,
    required this.vz,
    required this.damage,
    required this.life,
    this.piercing = false,
    this.crackPanel = false,
    this.bounces = 0,
    this.spinRate = 0.0,
  });

  final Node node;
  final bool fromPlayer1;
  int row;
  double x;
  double z;
  double vx;
  double vz;
  final int damage;
  double life;
  final bool piercing;
  final bool crackPanel;
  int bounces;
  double spinRate;
  double spinAngle = 0.0;
  bool hitTarget = false;
}

enum _StrikeVfxKind { column, lightning, tornado, explosion }

class _DelayedTileStrike {
  _DelayedTileStrike({
    required this.fromPlayer1,
    required this.tiles,
    required this.delay,
    required this.damage,
    required this.color,
    this.crackPanel = false,
    this.stunSeconds = 0.0,
    this.vfxKind = _StrikeVfxKind.column,
  });

  final bool fromPlayer1;
  final List<({int row, int col})> tiles;
  double delay;
  final int damage;
  final Color color;
  final bool crackPanel;
  final double stunSeconds;
  final _StrikeVfxKind vfxKind;
}

class _TransientVfx {
  _TransientVfx({
    required this.node,
    required this.life,
    required this.maxLife,
    required this.riseSpeed,
    required this.expandRate,
    required this.spinRate,
    this.parentNode,
    this.startPos,
    this.endPos,
    this.arcHeight = 0.0,
    this.moveSpeedX = 0.0,
    this.isBubble = false,
    this.driftX = 0.0,
    this.driftZ = 0.0,
  });

  final Node node;
  final Node? parentNode;
  double life;
  final double maxLife;
  final double riseSpeed;
  final double expandRate;
  final double spinRate;
  final vm.Vector3? startPos;
  final vm.Vector3? endPos;
  final double arcHeight;
  final double moveSpeedX;
  final bool isBubble;
  final double driftX;
  final double driftZ;
}

/// Real-time 6×3 Grid Mega Man Battle Network Combat Engine driving a live
/// `flutter_scene` [Scene]. Supports both **1P vs AI** and **Local 2P PvP**.
class NetBattleEngine {
  NetBattleEngine({
    required this.scene,
    required this.stage,
    required NetNaviProfile player1Profile,
    required NetNaviProfile player2Profile,
    required this.isLocalPvp,
    this.aiDifficulty = 2,
  }) {
    // Territory ownership: left 3 columns belong to Player 1, right 3 to Player 2
    _ownerIsP1 = List.generate(
      CyberArenaStage.rows,
      (_) => List.generate(CyberArenaStage.cols, (c) => c < 3),
    );
    _panelStates = List.generate(
      CyberArenaStage.rows,
      (_) => List.generate(CyberArenaStage.cols, (_) => PanelState.normal),
    );
    _panelWarnings = List.generate(
      CyberArenaStage.rows,
      (_) => List.generate(CyberArenaStage.cols, (_) => 0.0),
    );

    final rig1 = NaviMeshBuilder.build(player1Profile);
    rig1.root.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi / 2);
    scene.add(rig1.root);

    final rig2 = NaviMeshBuilder.build(player2Profile);
    rig2.root.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), -math.pi / 2);
    scene.add(rig2.root);

    p1 = FighterState(
      profile: player1Profile,
      isPlayer1: true,
      row: 1,
      col: 1,
      rig: rig1,
    );
    p2 = FighterState(
      profile: player2Profile,
      isPlayer1: false,
      row: 1,
      col: 4,
      rig: rig2,
    );

    _refillDrawPile(p1);
    _refillDrawPile(p2);

    p1.rig.root.position = CyberArenaStage.gridToWorld(p1.row, p1.col);
    p2.rig.root.position = CyberArenaStage.gridToWorld(p2.row, p2.col);
    // Pose both fighters in ready combat stance behind the Opening Chip Select overlay
    p1.rig.animate(time: 0.0, dt: 1 / 60, inCombat: true);
    p2.rig.animate(time: 0.0, dt: 1 / 60, inCombat: true);
    // Prepare the 5-chip opening hand; match stays paused until opening chips are confirmed!
    _refreshHandOffer();
    _updatePanels();
  }

  final Scene scene;
  final CyberArenaStage stage;
  final bool isLocalPvp;
  final int aiDifficulty;

  late final FighterState p1;
  late final FighterState p2;

  late final List<List<bool>> _ownerIsP1;
  late final List<List<PanelState>> _panelStates;
  late final List<List<double>> _panelWarnings;

  final List<_BattleProjectile> _projectiles = [];
  final List<_DelayedTileStrike> _delayedStrikes = [];
  final List<_TransientVfx> _vfxList = [];
  final List<CombatPopup> popups = [];

  /// Debug hot-reload helper: swaps both fighter rigs and Blender stage meshes
  /// in place after `.glb` assets hot-reload without resetting match state.
  void hotReloadModels() {
    stage.hotReloadBlenderMeshes(scene);
    for (final f in [p1, p2]) {
      final oldRoot = f.rig.root;
      final pos = oldRoot.position.clone();
      final rot = oldRoot.rotation.clone();
      scene.root.remove(oldRoot);
      final freshRig = NaviMeshBuilder.build(f.profile);
      freshRig.root
        ..position = pos
        ..rotation = rot;
      scene.add(freshRig.root);
      f.rig = freshRig;
      f.rig.animate(
        time: elapsed,
        dt: 1 / 60,
        inCombat: true,
        chargeRatio: f.charging ? f.chargeRatio : 0.0,
        defeated: f.isDefeated,
      );
    }
    _updatePanels();
  }
  final math.Random _rng = math.Random();

  // Shared GPU geometry & materials reused across rapid explosion bursts (avoids mid-fight GPU uploads!)
  late final Geometry _explosionCoreGeo = SphereGeometry(radius: 0.42, segments: 14, rings: 10);
  late final PhysicallyBasedMaterial _explosionInnerMat = PhysicallyBasedMaterial()
    ..baseColorFactor = colorToLinearVec4(Colors.white, alphaOverride: 0.95)
    ..emissiveFactor = colorToHdrVec4(Colors.white, intensity: 2.10);
  final Map<int, PhysicallyBasedMaterial> _explosionOuterMats = {};
  bool _hasPanelWarnings = false;

  static const double deletionDuration = 1.85;

  double elapsed = 0.0;
  double customGauge = 0.0; // Starts at 0% when match begins; fills to 1.0 in ~6.5s
  bool paused = true; // Starts paused until player picks opening battle chips
  bool awaitingOpeningChips = true;
  bool battleOver = false;
  bool? player1Won;
  double deathSequenceElapsed = 0.0;

  bool get isDeathSequenceFinished =>
      battleOver && deathSequenceElapsed >= deletionDuration;

  String bannerText = 'SELECT YOUR OPENING BATTLE CHIPS!';
  double bannerTimer = 0.0;

  // Chip Select hand (5 random chips from P1's folder)
  List<BattleChip> customHand = [];

  // AI timers (kept fair & readable; no infinite mid-fight chip refills!)
  double _aiMoveTimer = 0.85;
  double _aiFireTimer = 1.2;
  double _aiChipTimer = 4.0;
  double _aiChipReloadTimer = 12.0;
  double _aiDodgeCooldown = 0.0;
  int _popupSeq = 0;

  void _refillDrawPile(FighterState f) {
    final ids = f.profile.chipFolder.isNotEmpty
        ? f.profile.chipFolder
        : NetNaviProfile.defaultStarterFolder;
    f.drawPile
      ..clear()
      ..addAll(ids.map(BattleChipCatalog.byId));
    f.drawPile.shuffle(_rng);
  }

  void _refreshHandOffer() {
    customHand = [];
    for (var i = 0; i < 5; i++) {
      if (p1.drawPile.isEmpty) _refillDrawPile(p1);
      customHand.add(p1.drawPile.removeLast());
    }
  }

  bool get isCustomReady => customGauge >= 1.0 && !battleOver;

  void openCustomChipScreen() {
    if (!isCustomReady) return;
    paused = true;
    _refreshHandOffer();
  }

  void confirmSelectedChips(List<BattleChip> selected) {
    final wasOpening = awaitingOpeningChips;
    p1.chipQueue
      ..clear()
      ..addAll(selected);

    // Top up P2's chip queue on opening pick and each Custom Select cycle (3 in 2P PvP; 1-2 for CPU)
    p2.chipQueue.clear();
    final p2RefillCount = isLocalPvp ? 3 : (aiDifficulty >= 4 ? 2 : 1);
    for (var i = 0; i < p2RefillCount; i++) {
      if (p2.drawPile.isEmpty) _refillDrawPile(p2);
      p2.chipQueue.add(p2.drawPile.removeLast());
    }
    _aiChipReloadTimer = (13.0 - aiDifficulty * 0.7).clamp(9.0, 13.0);
    _aiChipTimer = math.max(_aiChipTimer, 2.2);
    customGauge = 0.0;
    paused = false;
    awaitingOpeningChips = false;
    _showBanner(
      wasOpening ? 'BATTLE ROUTINE, SET! EXECUTE!' : 'CHIPS LOADED! EXECUTE!',
      duration: wasOpening ? 1.8 : 1.6,
    );
  }

  void _showBanner(String text, {double duration = 1.6}) {
    bannerText = text;
    bannerTimer = duration;
  }

  void _addPopup(String text, Color color, bool isLeft) {
    popups.add(
      CombatPopup(
        id: _popupSeq++,
        text: text,
        color: color,
        isLeftSide: isLeft,
      ),
    );
    if (popups.length > 8) popups.removeAt(0);
  }

  // ---- INPUT ACTIONS ----

  void moveFighter(FighterState f, int dRow, int dCol) {
    if (paused || battleOver || f.isDefeated || f.stunTimer > 0) return;
    if (f.moveCooldown > 0) return;

    final nextRow = (f.row + dRow).clamp(0, CyberArenaStage.rows - 1);
    final nextCol = (f.col + dCol).clamp(0, CyberArenaStage.cols - 1);
    if (nextRow == f.row && nextCol == f.col) return;

    // Must own target panel and panel must not be broken!
    if (_ownerIsP1[nextRow][nextCol] != f.isPlayer1) return;
    if (_panelStates[nextRow][nextCol] == PanelState.broken) return;

    // Leaving a cracked panel breaks it behind you (classic Battle Network!)
    if (_panelStates[f.row][f.col] == PanelState.cracked) {
      _panelStates[f.row][f.col] = PanelState.broken;
    }

    final dColSigned = (nextCol - f.col).toDouble();
    final dRowSigned = (nextRow - f.row).toDouble();
    f.moveStartX = f.visualX;
    f.moveStartZ = f.visualZ;
    f.moveProgress = 0.0;
    f.moveDuration = (f.profile.stats.moveCooldown * 0.88).clamp(0.12, 0.19);
    f.dashDirX = dColSigned;
    // Fighter-local forward (+Z) and lateral (+X) directions for natural 2D leaning & strides
    if (f.isPlayer1) {
      f.dashForward = dColSigned;
      f.dashLateral = -dRowSigned;
    } else {
      f.dashForward = -dColSigned;
      f.dashLateral = dRowSigned;
    }
    f.row = nextRow;
    f.col = nextCol;
    f.moveCooldown = f.profile.stats.moveCooldown;
    f.moveDash = 1.0;
  }

  void setCharging(FighterState f, bool isCharging) {
    if (paused || battleOver || f.isDefeated) {
      f.charging = false;
      f.chargeTime = 0.0;
      return;
    }
    if (isCharging) {
      if (!f.charging) {
        // Immediate tap shot!
        fireBuster(f, charged: false);
      }
      f.charging = true;
    } else {
      if (f.charging && f.chargeRatio >= 0.95) {
        fireBuster(f, charged: true);
      }
      f.charging = false;
      f.chargeTime = 0.0;
    }
  }

  /// Returns the exact 3D world-space tip of the fighter's right-arm Mega Buster
  /// / weapon muzzle while aiming downrange (`Forearm.R` + `Acc_Weapon_MegaBuster`).
  vm.Vector3 _armMuzzleWorldPos(FighterState f, {double forwardExtra = 0.0}) {
    final dir = f.isPlayer1 ? 1.0 : -1.0;
    return vm.Vector3(
      f.visualX + dir * (0.72 + forwardExtra),
      1.31,
      f.visualZ - dir * 0.14,
    );
  }

  void fireBuster(FighterState f, {bool charged = false}) {
    if (paused || battleOver || f.isDefeated || f.stunTimer > 0) return;
    if (!charged && f.busterCooldown > 0) return;

    f.busterCooldown = f.profile.stats.busterCooldown;
    f.busterRecoil = 1.0;

    final dir = f.isPlayer1 ? 1.0 : -1.0;
    // Physical recoil kickback impulse for natural shooting weight
    f.velX -= dir * (charged ? 2.4 : 1.1);
    final dmg = charged
        ? f.profile.stats.chargeShotDamage
        : f.profile.stats.busterDamage;
    final color = f.profile.glowColor;

    final muzzle = _armMuzzleWorldPos(f);

    final node = BattleVfxBuilder.buildBusterShot(
      color,
      dir: dir,
      charged: charged,
    )..position = muzzle;
    scene.add(node);

    _projectiles.add(
      _BattleProjectile(
        node: node,
        fromPlayer1: f.isPlayer1,
        row: f.row,
        x: muzzle.x,
        z: muzzle.z,
        vx: dir * (charged ? 7.2 : 9.2),
        vz: 0.0,
        damage: dmg,
        life: 2.2,
        piercing: charged,
      ),
    );
  }

  void useNextChip(FighterState f) {
    if (paused || battleOver || f.isDefeated || f.stunTimer > 0) return;
    if (f.chipQueue.isEmpty) return;

    final chip = f.chipQueue.removeAt(0);
    _executeChip(f, chip);
  }

  void useExAbility(FighterState f) {
    if (paused || battleOver || f.isDefeated || f.stunTimer > 0) return;
    if (f.exGauge < 1.0) return;
    f.exGauge = 0.0;

    final ex = f.profile.exAbility;
    final target = f.isPlayer1 ? p2 : p1;
    final dir = f.isPlayer1 ? 1 : -1;
    _showBanner('${f.profile.name.toUpperCase()} • ${ex.label.toUpperCase()}!');

    switch (ex) {
      case ExAbility.cyberSlash:
        f.swordSwing = 1.0;
        _attachHandWeaponOverlay(
          f,
          BattleVfxBuilder.buildArmSwordOverlay(f.profile.glowColor, length: 1.55),
          life: 0.72,
        );
        final tiles = <({int row, int col})>[];
        for (var r = 0; r < CyberArenaStage.rows; r++) {
          for (var dc = 1; dc <= 3; dc++) {
            final c = f.col + dir * dc;
            if (c >= 0 && c < CyberArenaStage.cols) {
              tiles.add((row: r, col: c));
            }
          }
        }
        _spawnSlashWave(f, f.profile.glowColor, scale: 1.9, cross: true);
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: tiles,
            delay: 0.22,
            damage: ex.basePower,
            color: f.profile.glowColor,
          ),
        );
      case ExAbility.plasmaOverdrive:
        f.busterRecoil = 1.0;
        for (var i = 0; i < 3; i++) {
          final muzzle = _armMuzzleWorldPos(f, forwardExtra: i * 0.72);
          final node = BattleVfxBuilder.buildBusterShot(
            f.profile.glowColor,
            dir: dir.toDouble(),
            charged: true,
            overdrive: true,
          )..position = muzzle;
          scene.add(node);
          _projectiles.add(
            _BattleProjectile(
              node: node,
              fromPlayer1: f.isPlayer1,
              row: f.row,
              x: muzzle.x,
              z: muzzle.z,
              vx: dir * 8.4,
              vz: 0,
              damage: (ex.basePower / 2.2).round(),
              life: 2.2,
              piercing: true,
            ),
          );
        }
      case ExAbility.aegisMatrix:
        f.hp = (f.hp + 120).clamp(0, f.maxHp);
        f.barrierHp = math.max(f.barrierHp, 100);
        f.barrierTimer = 3.0;
        _addPopup('+120 HP', const Color(0xFF00E676), f.isPlayer1);
        final c = (f.col + dir).clamp(0, CyberArenaStage.cols - 1);
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: [
              (row: 0, col: c),
              (row: 1, col: c),
              (row: 2, col: c),
            ],
            delay: 0.18,
            damage: ex.basePower,
            color: const Color(0xFF00E5FF),
          ),
        );
      case ExAbility.voltStorm:
        final enemyTiles = <({int row, int col})>[];
        for (var r = 0; r < CyberArenaStage.rows; r++) {
          for (var c = 0; c < CyberArenaStage.cols; c++) {
            if (_ownerIsP1[r][c] != f.isPlayer1) {
              enemyTiles.add((row: r, col: c));
            }
          }
        }
        enemyTiles.shuffle(_rng);
        final chosen = [
          (row: target.row, col: target.col),
          ...enemyTiles.take(3),
        ];
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: chosen,
            delay: 0.55,
            damage: ex.basePower,
            color: const Color(0xFFFFEA00),
            stunSeconds: 0.75,
            vfxKind: _StrikeVfxKind.lightning,
          ),
        );
      case ExAbility.novaColumn:
        final col = target.col;
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: [
              (row: 0, col: col),
              (row: 1, col: col),
              (row: 2, col: col),
            ],
            delay: 0.48,
            damage: ex.basePower,
            color: f.profile.glowColor,
            crackPanel: true,
            vfxKind: _StrikeVfxKind.explosion,
          ),
        );
    }
  }

  void _executeChip(FighterState f, BattleChip chip) {
    final dir = f.isPlayer1 ? 1 : -1;
    final target = f.isPlayer1 ? p2 : p1;
    _showBanner('${f.profile.name}: ${chip.name.toUpperCase()}!', duration: 1.1);

    switch (chip.kind) {
      case ChipKind.projectile:
        f.busterRecoil = 1.0;
        final isHeavy = chip.id == 'hi_cannon';
        f.velX -= dir * (isHeavy ? 3.2 : 2.1);
        // Materialize a real sculpted Arm Cannon right onto the character's hand!
        _attachHandWeaponOverlay(
          f,
          BattleVfxBuilder.buildArmCannonOverlay(chip.accentColor, heavy: isHeavy),
          life: isHeavy ? 0.78 : 0.68,
        );
        final muzzle = _armMuzzleWorldPos(f, forwardExtra: 0.24);
        final node = BattleVfxBuilder.buildCannonShell(
          chip.accentColor,
          heavy: isHeavy,
          dir: dir.toDouble(),
        )..position = muzzle;
        scene.add(node);
        _projectiles.add(
          _BattleProjectile(
            node: node,
            fromPlayer1: f.isPlayer1,
            row: f.row,
            x: muzzle.x,
            z: muzzle.z,
            vx: dir * (isHeavy ? 9.6 : 8.6),
            vz: 0,
            damage: chip.damage,
            life: 2.2,
            piercing: isHeavy,
          ),
        );
      case ChipKind.wideSword:
        f.swordSwing = 1.0;
        f.velX += dir * 3.8;
        _attachHandWeaponOverlay(
          f,
          BattleVfxBuilder.buildArmSwordOverlay(const Color(0xFF00E5FF), length: 1.05),
          life: 0.62,
        );
        final col = f.col + dir;
        if (col >= 0 && col < CyberArenaStage.cols) {
          _spawnSlashWave(f, const Color(0xFF00E5FF), scale: 1.35);
          _applyInstantTileHit(
            f,
            [
              (row: 0, col: col),
              (row: 1, col: col),
              (row: 2, col: col),
            ],
            chip.damage,
            const Color(0xFF00E5FF),
          );
        }
      case ChipKind.longSword:
        f.swordSwing = 1.0;
        f.velX += dir * 4.2;
        _attachHandWeaponOverlay(
          f,
          BattleVfxBuilder.buildArmSwordOverlay(const Color(0xFF69F0AE), length: 1.65),
          life: 0.64,
        );
        final tiles = <({int row, int col})>[];
        for (var dc = 1; dc <= 2; dc++) {
          final c = f.col + dir * dc;
          if (c >= 0 && c < CyberArenaStage.cols) {
            tiles.add((row: f.row, col: c));
          }
        }
        _spawnSlashWave(f, const Color(0xFF69F0AE), scale: 1.15);
        _applyInstantTileHit(f, tiles, chip.damage, const Color(0xFF69F0AE));
      case ChipKind.crossBlade:
        f.swordSwing = 1.0;
        f.velX += dir * 4.6;
        _attachHandWeaponOverlay(
          f,
          BattleVfxBuilder.buildArmSwordOverlay(const Color(0xFFE040FB), length: 1.45),
          life: 0.68,
        );
        final tiles = <({int row, int col})>[];
        final c1 = f.col + dir;
        final c2 = f.col + dir * 2;
        if (c1 >= 0 && c1 < CyberArenaStage.cols) {
          for (var r = 0; r < CyberArenaStage.rows; r++) {
            tiles.add((row: r, col: c1));
          }
        }
        if (c2 >= 0 && c2 < CyberArenaStage.cols) {
          tiles.add((row: f.row, col: c2));
        }
        _spawnSlashWave(f, const Color(0xFFE040FB), scale: 1.55, cross: true);
        _applyInstantTileHit(f, tiles, chip.damage, const Color(0xFFE040FB));
      case ChipKind.areaGrab:
        // Steal opponent's frontmost column (keeping at least 1 enemy column!)
        int? stealCol;
        if (f.isPlayer1) {
          for (var c = 0; c < CyberArenaStage.cols - 1; c++) {
            if (_ownerIsP1.any((row) => !row[c])) {
              stealCol = c;
              break;
            }
          }
        } else {
          for (var c = CyberArenaStage.cols - 1; c >= 1; c--) {
            if (_ownerIsP1.any((row) => row[c])) {
              stealCol = c;
              break;
            }
          }
        }
        if (stealCol != null) {
          final spearColor = f.isPlayer1 ? const Color(0xFF00E5FF) : const Color(0xFFFF2E63);
          for (var r = 0; r < CyberArenaStage.rows; r++) {
            final occupiedByTarget = target.row == r && target.col == stealCol;
            _spawnAreaGrabSpear(r, stealCol, spearColor);
            if (!occupiedByTarget) {
              _ownerIsP1[r][stealCol] = f.isPlayer1;
            } else {
              _dealDamage(f, target, chip.damage);
            }
          }
          _addPopup('AREA GRAB!', const Color(0xFF00E5FF), f.isPlayer1);
        }
      case ChipKind.fireTower:
        f.busterRecoil = 0.8;
        final startX = f.visualX + dir * 0.75;
        final startZ = f.visualZ;
        final node = BattleVfxBuilder.buildFireTower()
          ..position = vm.Vector3(startX, 0.16, startZ);
        scene.add(node);
        _projectiles.add(
          _BattleProjectile(
            node: node,
            fromPlayer1: f.isPlayer1,
            row: f.row,
            x: startX,
            z: startZ,
            vx: dir * 5.2,
            vz: 0,
            damage: chip.damage,
            life: 2.6,
            piercing: true,
            crackPanel: true,
            spinRate: 7.5,
          ),
        );
      case ChipKind.aquaWave:
        f.busterRecoil = 0.8;
        final startX = f.visualX + dir * 0.75;
        final startZ = f.visualZ;
        final node = BattleVfxBuilder.buildAquaWave(dir: dir.toDouble())
          ..position = vm.Vector3(startX, 0.16, startZ);
        scene.add(node);
        _projectiles.add(
          _BattleProjectile(
            node: node,
            fromPlayer1: f.isPlayer1,
            row: f.row,
            x: startX,
            z: startZ,
            vx: dir * 6.4,
            vz: 0,
            damage: chip.damage,
            life: 2.4,
            piercing: true,
          ),
        );
      case ChipKind.elecPulse:
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: [(row: target.row, col: target.col)],
            delay: 0.45,
            damage: chip.damage,
            color: const Color(0xFFFFEA00),
            stunSeconds: 0.85,
            vfxKind: _StrikeVfxKind.lightning,
          ),
        );
      case ChipKind.woodTornado:
        final targetCol = (f.col + dir * 2).clamp(0, CyberArenaStage.cols - 1);
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: [(row: f.row, col: targetCol)],
            delay: 0.25,
            damage: chip.damage,
            color: const Color(0xFF00E676),
            vfxKind: _StrikeVfxKind.tornado,
          ),
        );
      case ChipKind.recover:
        f.hp = (f.hp + chip.damage).clamp(0, f.maxHp);
        _addPopup('+${chip.damage} HP', const Color(0xFF00E676), f.isPlayer1);
      case ChipKind.barrier:
        f.barrierHp = math.max(f.barrierHp, chip.damage);
        f.barrierTimer = 3.0;
      case ChipKind.reflector:
        f.reflectorTimer = 1.4;
      case ChipKind.airHoc:
        final startX = f.visualX + dir * 0.65;
        final startZ = f.visualZ;
        final node = BattleVfxBuilder.buildAirHocDisc()
          ..position = vm.Vector3(startX, 0.26, startZ);
        scene.add(node);
        _projectiles.add(
          _BattleProjectile(
            node: node,
            fromPlayer1: f.isPlayer1,
            row: f.row,
            x: startX,
            z: startZ,
            vx: dir * 5.2,
            vz: (_rng.nextBool() ? 1 : -1) * 3.8,
            damage: chip.damage,
            life: 3.2,
            bounces: 3,
            spinRate: 11.0,
          ),
        );
      case ChipKind.crackerBomb:
        f.busterRecoil = 0.65;
        final landingCol = (f.col + dir * 3).clamp(0, CyberArenaStage.cols - 1);
        final tiles = <({int row, int col})>[
          (row: f.row, col: landingCol),
          if (f.row > 0) (row: f.row - 1, col: landingCol),
          if (f.row < CyberArenaStage.rows - 1) (row: f.row + 1, col: landingCol),
        ];
        // Launch an actual lobbed 3D bomb arcing from the character's hand!
        final bombStart = vm.Vector3(f.visualX + dir * 0.4, 1.15, f.visualZ);
        final bombEnd = CyberArenaStage.gridToWorld(f.row, landingCol, y: 0.25);
        final bombNode = BattleVfxBuilder.buildCrackerBomb()..position = bombStart;
        scene.add(bombNode);
        _vfxList.add(
          _TransientVfx(
            node: bombNode,
            life: 0.78,
            maxLife: 0.78,
            riseSpeed: 0.0,
            expandRate: 0.15,
            spinRate: 9.0,
            startPos: bombStart,
            endPos: bombEnd,
            arcHeight: 2.1,
          ),
        );
        _delayedStrikes.add(
          _DelayedTileStrike(
            fromPlayer1: f.isPlayer1,
            tiles: tiles,
            delay: 0.78,
            damage: chip.damage,
            color: const Color(0xFFFF5722),
            crackPanel: true,
            vfxKind: _StrikeVfxKind.explosion,
          ),
        );
      case ChipKind.meteorRain:
        final enemyTiles = <({int row, int col})>[];
        for (var r = 0; r < CyberArenaStage.rows; r++) {
          for (var c = 0; c < CyberArenaStage.cols; c++) {
            if (_ownerIsP1[r][c] != f.isPlayer1) {
              enemyTiles.add((row: r, col: c));
            }
          }
        }
        enemyTiles.shuffle(_rng);
        for (var i = 0; i < 5 && i < enemyTiles.length; i++) {
          final tile = i == 0 ? (row: target.row, col: target.col) : enemyTiles[i];
          final strikeDelay = 0.68 + i * 0.28;
          // Drop an actual blazing 3D meteor streaking diagonally down from orbit!
          final endPos = CyberArenaStage.gridToWorld(tile.row, tile.col, y: 0.22);
          final startPos = vm.Vector3(endPos.x - dir * 1.8, 6.2, endPos.z - 0.6);
          final meteorNode = BattleVfxBuilder.buildMeteor()
            ..position = startPos
            ..rotation = vm.Quaternion.euler(0, 0.12, -dir * 0.30);
          scene.add(meteorNode);
          _vfxList.add(
            _TransientVfx(
              node: meteorNode,
              life: strikeDelay,
              maxLife: strikeDelay,
              riseSpeed: 0.0,
              expandRate: 0.0,
              spinRate: 0.0,
              startPos: startPos,
              endPos: endPos,
            ),
          );
          _delayedStrikes.add(
            _DelayedTileStrike(
              fromPlayer1: f.isPlayer1,
              tiles: [tile],
              delay: strikeDelay,
              damage: (chip.damage / 2.6).round(),
              color: const Color(0xFFFF3D00),
              crackPanel: true,
              vfxKind: _StrikeVfxKind.explosion,
            ),
          );
        }
      case ChipKind.neoLaser:
        f.busterRecoil = 1.0;
        _attachHandWeaponOverlay(
          f,
          BattleVfxBuilder.buildArmLaserEmitterOverlay(const Color(0xFFE040FB)),
          life: 0.78,
        );
        final beamTiles = <({int row, int col})>[];
        for (var c = f.col + dir; c >= 0 && c < CyberArenaStage.cols; c += dir) {
          beamTiles.add((row: f.row, col: c));
        }
        _spawnLaserBeam(f, const Color(0xFFE040FB));
        _applyInstantTileHit(f, beamTiles, chip.damage, const Color(0xFFE040FB));
    }
  }

  void _applyInstantTileHit(
    FighterState attacker,
    List<({int row, int col})> tiles,
    int damage,
    Color vfxColor, {
    bool crackPanel = false,
    double stunSeconds = 0.0,
    _StrikeVfxKind vfxKind = _StrikeVfxKind.column,
  }) {
    final target = attacker.isPlayer1 ? p2 : p1;
    var hit = false;
    for (final t in tiles) {
      switch (vfxKind) {
        case _StrikeVfxKind.lightning:
          _spawnLightningBolt(t.row, t.col, vfxColor);
        case _StrikeVfxKind.tornado:
          _spawnWoodTornado(t.row, t.col);
        case _StrikeVfxKind.explosion:
          _spawnExplosionBurst(t.row, t.col, vfxColor);
        case _StrikeVfxKind.column:
          _spawnColumnFlash(t.row, t.col, vfxColor);
      }
      if (crackPanel && _panelStates[t.row][t.col] == PanelState.normal) {
        _panelStates[t.row][t.col] = PanelState.cracked;
      }
      if (!hit && target.row == t.row && target.col == t.col) {
        hit = true;
        _dealDamage(attacker, target, damage, stunSeconds: stunSeconds);
      }
    }
  }

  void _dealDamage(
    FighterState attacker,
    FighterState defender,
    int baseDamage, {
    double stunSeconds = 0.0,
  }) {
    if (battleOver || defender.isDefeated) return;

    // Reflector counter check!
    if (defender.reflectorTimer > 0) {
      defender.reflectorTimer = 0;
      _dealDamage(defender, attacker, 110);
      return;
    }

    var totalDmg = baseDamage;

    if (defender.barrierHp > 0) {
      final absorbed = math.min(defender.barrierHp, totalDmg);
      defender.barrierHp -= absorbed;
      if (defender.barrierHp <= 0) {
        defender.barrierTimer = 0.0;
      }
      totalDmg -= absorbed;
      if (totalDmg <= 0) {
        return;
      }
    }

    defender.hp = (defender.hp - totalDmg).clamp(0, defender.maxHp);
    defender.hitFlash = 1.0;
    // Physical knockback stagger impulse away from the attacker
    final knockDir = defender.isPlayer1 ? -1.0 : 1.0;
    defender.velX += knockDir * 4.2;
    if (stunSeconds > 0) {
      defender.stunTimer = math.max(defender.stunTimer, stunSeconds);
    }

    attacker.exGauge = (attacker.exGauge + 0.14).clamp(0.0, 1.0);
    defender.exGauge = (defender.exGauge + 0.10).clamp(0.0, 1.0);

    _addPopup(
      '-$totalDmg',
      const Color(0xFFFF5252),
      defender.isPlayer1,
    );

    if (defender.hp <= 0) {
      battleOver = true;
      player1Won = attacker.isPlayer1;
      deathSequenceElapsed = 0.0;
      defender.charging = false;
      defender.chargeTime = 0.0;
      defender.barrierHp = 0;
      defender.barrierTimer = 0.0;
      defender.reflectorTimer = 0.0;
      defender.deletionTime = 0.0;
      defender.deletionBubbleAccum = 0.0;
      defender.deletionAngle = _rng.nextDouble() * math.pi * 2.0;
      defender.deletionBurstDone = false;

      // Clear lingering projectiles, delayed strikes, and warning telegraphs so
      // the spotlight is purely on the GBA deletion bubble sequence!
      for (final p in _projectiles) {
        scene.root.remove(p.node);
      }
      _projectiles.clear();
      _delayedStrikes.clear();
      for (var r = 0; r < CyberArenaStage.rows; r++) {
        for (var c = 0; c < CyberArenaStage.cols; c++) {
          _panelWarnings[r][c] = 0.0;
        }
      }
      // Remove any temporary hand weapon overlay from the defeated fighter
      final host = defender.rig.weaponNode;
      for (var i = _vfxList.length - 1; i >= 0; i--) {
        if (identical(_vfxList[i].parentNode, host)) {
          host.remove(_vfxList[i].node);
          _vfxList.removeAt(i);
        }
      }

      // Immediate opening pop of 5 glowing MMBN deletion bubbles right around defender!
      _spawnOpeningDeletionBubbles(defender);

      _showBanner(
        player1Won! ? 'ENEMY DELETED! VICTORY!' : 'NAVI DELETED! DEFEAT!',
        duration: 99.0,
      );
    }
  }

  // ---- 3D VFX SPAWNERS ----

  void _attachHandWeaponOverlay(FighterState f, Node overlay, {double life = 0.42}) {
    final host = f.rig.weaponNode;
    // Remove any existing temporary overlay on this fighter's hand first
    for (var i = _vfxList.length - 1; i >= 0; i--) {
      if (identical(_vfxList[i].parentNode, host)) {
        host.remove(_vfxList[i].node);
        _vfxList.removeAt(i);
      }
    }
    host.add(overlay);
    _vfxList.add(
      _TransientVfx(
        node: overlay,
        parentNode: host,
        life: life,
        maxLife: life,
        riseSpeed: 0.0,
        expandRate: 0.0,
        spinRate: 0.0,
      ),
    );
  }

  void _spawnSlashWave(
    FighterState f,
    Color color, {
    double scale = 1.0,
    bool cross = false,
  }) {
    final dir = f.isPlayer1 ? 1.0 : -1.0;
    final node = BattleVfxBuilder.buildSlashCrescent(
      color,
      dir: dir,
      scale: scale,
      cross: cross,
    )..position = vm.Vector3(
        f.visualX + dir * 0.95,
        0.95,
        f.visualZ,
      );
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: 0.52,
        maxLife: 0.52,
        riseSpeed: 0.08,
        expandRate: 0.45,
        spinRate: 0.0,
        moveSpeedX: dir * 2.4,
      ),
    );
  }

  void _spawnLightningBolt(int row, int col, Color color) {
    final node = BattleVfxBuilder.buildLightningBolt(color)
      ..position = CyberArenaStage.gridToWorld(row, col, y: 0.16);
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: 0.60,
        maxLife: 0.60,
        riseSpeed: 0.0,
        expandRate: 0.18,
        spinRate: 2.0,
      ),
    );
  }

  void _spawnWoodTornado(int row, int col) {
    final node = BattleVfxBuilder.buildWoodTornado()
      ..position = CyberArenaStage.gridToWorld(row, col, y: 0.16);
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: 0.95,
        maxLife: 0.95,
        riseSpeed: 0.22,
        expandRate: 0.35,
        spinRate: 12.0,
      ),
    );
  }

  void _spawnExplosionBurst(int row, int col, Color color) {
    final pos = CyberArenaStage.gridToWorld(row, col, y: 0.35);
    final burst = Node(name: 'vfx_explosion_burst')..position = pos;
    final outerMat = _explosionOuterMats.putIfAbsent(
      color.toARGB32(),
      () => PhysicallyBasedMaterial()
        ..baseColorFactor = colorToLinearVec4(color, alphaOverride: 0.64)
        ..emissiveFactor = colorToHdrVec4(const Color(0xFFFFAB00), intensity: 1.55)
        ..alphaMode = AlphaMode.blend,
    );
    burst.add(Node(mesh: Mesh(_explosionCoreGeo, outerMat)));
    burst.add(
      Node(mesh: Mesh(_explosionCoreGeo, _explosionInnerMat))
        ..scale = vm.Vector3.all(0.55),
    );
    scene.add(burst);
    _vfxList.add(
      _TransientVfx(
        node: burst,
        life: 0.54,
        maxLife: 0.54,
        riseSpeed: 0.62,
        expandRate: 1.55,
        spinRate: 0.0,
      ),
    );
  }

  void _spawnAreaGrabSpear(int row, int col, Color color) {
    final endPos = CyberArenaStage.gridToWorld(row, col, y: 0.16);
    final startPos = vm.Vector3(endPos.x, 3.2, endPos.z);
    final node = BattleVfxBuilder.buildAreaGrabSpear(color)..position = startPos;
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: 0.65,
        maxLife: 0.65,
        riseSpeed: 0.0,
        expandRate: 0.0,
        spinRate: 0.0,
        startPos: startPos,
        endPos: endPos,
      ),
    );
  }

  void _spawnColumnFlash(int row, int col, Color color) {
    final node = BattleVfxBuilder.buildTileImpactFlare(color)
      ..position = CyberArenaStage.gridToWorld(row, col, y: 0.16);
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: 0.44,
        maxLife: 0.44,
        riseSpeed: 0.16,
        expandRate: 0.30,
        spinRate: 0.0,
      ),
    );
  }

  void _spawnLaserBeam(FighterState f, Color color) {
    final dir = f.isPlayer1 ? 1.0 : -1.0;
    f.velX -= dir * 3.0;
    final muzzle = _armMuzzleWorldPos(f);
    final node = BattleVfxBuilder.buildNeoLaserBeam(color, dir: dir)
      ..position = vm.Vector3(
        muzzle.x + dir * 3.65,
        muzzle.y,
        muzzle.z,
      );
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: 0.76,
        maxLife: 0.76,
        riseSpeed: 0.0,
        expandRate: -0.40,
        spinRate: 0.0,
      ),
    );
  }

  void _spawnDeletionBubble(
    FighterState f, {
    required double radius,
    required vm.Vector3 offset,
    required double riseSpeed,
    required double driftX,
    required double driftZ,
    required double life,
    required bool whiteHot,
    Color? colorOverride,
  }) {
    final color = colorOverride ?? f.profile.glowColor;
    final node = BattleVfxBuilder.buildDeletionBubble(
      color,
      radius: radius,
      whiteHot: whiteHot,
    )
      ..position = vm.Vector3(
        f.visualX + offset.x,
        0.16 + offset.y,
        f.visualZ + offset.z,
      )
      ..scale = vm.Vector3.all(0.25);
    scene.add(node);
    _vfxList.add(
      _TransientVfx(
        node: node,
        life: life,
        maxLife: life,
        riseSpeed: riseSpeed,
        expandRate: 0.0,
        spinRate: 0.0,
        isBubble: true,
        driftX: driftX,
        driftZ: driftZ,
      ),
    );
  }

  Color _pickDeletionBubbleColor(FighterState f) {
    final roll = _rng.nextDouble();
    if (roll < 0.45) return f.profile.glowColor;
    if (roll < 0.78) return const Color(0xFF56F0FF); // Classic MMBN luminous ice-cyan
    return const Color(0xFFFFE55C); // Radiant gold deletion flash accent
  }

  void _spawnOpeningDeletionBubbles(FighterState f) {
    // 6 evenly spaced bubbles radiating 360° outward from ankle to head!
    const heights = [0.36, 0.62, 0.88, 1.12, 1.34, 1.50];
    final baseAngle = f.deletionAngle;
    for (var i = 0; i < heights.length; i++) {
      final angle = baseAngle +
          (i / heights.length) * math.pi * 2.0 +
          (_rng.nextDouble() - 0.5) * 0.22;
      final startRadius = 0.24 + _rng.nextDouble() * 0.14;
      final outSpeed = 1.45 + _rng.nextDouble() * 0.70;
      final whiteHot = i.isEven;
      _spawnDeletionBubble(
        f,
        radius: 0.095 + _rng.nextDouble() * 0.075,
        offset: vm.Vector3(
          math.cos(angle) * startRadius,
          heights[i],
          math.sin(angle) * startRadius,
        ),
        riseSpeed: 0.38 + _rng.nextDouble() * 0.38,
        driftX: math.cos(angle) * outSpeed,
        driftZ: math.sin(angle) * outSpeed,
        life: 0.56 + _rng.nextDouble() * 0.18,
        whiteHot: whiteHot,
        colorOverride: _pickDeletionBubbleColor(f),
      );
    }
  }

  void _updateDeletionSequence(FighterState f, double dt) {
    f.deletionTime += dt;

    // Staggered 360° golden-angle bubbles radiating outward across all directions (0.0..1.10s)
    if (deathSequenceElapsed <= 1.10) {
      f.deletionBubbleAccum += dt;
      const interval = 0.058;
      const goldenAngle = 2.399963229728653;
      while (f.deletionBubbleAccum >= interval) {
        f.deletionBubbleAccum -= interval;
        final burstCount = deathSequenceElapsed > 0.70 ? 2 : 1;
        for (var b = 0; b < burstCount; b++) {
          f.deletionAngle += goldenAngle;
          final angle = f.deletionAngle + (_rng.nextDouble() - 0.5) * 0.18;
          final startRadius = 0.20 + _rng.nextDouble() * 0.16;
          final y = 0.26 + _rng.nextDouble() * 1.32;
          final outSpeed = 1.50 + _rng.nextDouble() * 1.15;
          final whiteHot = _rng.nextDouble() < 0.36;
          _spawnDeletionBubble(
            f,
            radius: 0.085 + _rng.nextDouble() * 0.105,
            offset: vm.Vector3(
              math.cos(angle) * startRadius,
              y,
              math.sin(angle) * startRadius,
            ),
            riseSpeed: 0.35 + _rng.nextDouble() * 0.55,
            driftX: math.cos(angle) * outSpeed,
            driftZ: math.sin(angle) * outSpeed,
            life: 0.54 + _rng.nextDouble() * 0.24,
            whiteHot: whiteHot,
            colorOverride: _pickDeletionBubbleColor(f),
          );
        }
      }
    }

    // Climax 360° omnidirectional MMBN deletion burst at ~0.95s as fighter dissolves!
    if (deathSequenceElapsed >= 0.95 && !f.deletionBurstDone) {
      f.deletionBurstDone = true;
      final baseYaw = _rng.nextDouble() * math.pi * 2.0;
      // 3 distinct elevation tiers evenly distributed around full 360° azimuth:
      // 10 mid-body radial ring + 6 upper diagonal dome + 4 lower ankle/knee ring
      final tiers = [
        (count: 10, yMin: 0.72, yMax: 1.06, speedMin: 2.05, speedMax: 3.05, riseMin: 0.35, riseMax: 0.65, yawOff: 0.0),
        (count: 6, yMin: 1.14, yMax: 1.48, speedMin: 1.65, speedMax: 2.55, riseMin: 0.65, riseMax: 1.00, yawOff: math.pi / 6),
        (count: 4, yMin: 0.34, yMax: 0.62, speedMin: 1.80, speedMax: 2.65, riseMin: 0.25, riseMax: 0.48, yawOff: math.pi / 4),
      ];
      var idx = 0;
      for (final tier in tiers) {
        for (var i = 0; i < tier.count; i++) {
          final angle = baseYaw +
              tier.yawOff +
              (i / tier.count) * math.pi * 2.0 +
              (_rng.nextDouble() - 0.5) * 0.16;
          final startRadius = 0.22 + _rng.nextDouble() * 0.14;
          final outSpeed =
              tier.speedMin + _rng.nextDouble() * (tier.speedMax - tier.speedMin);
          final rise =
              tier.riseMin + _rng.nextDouble() * (tier.riseMax - tier.riseMin);
          final y = tier.yMin + _rng.nextDouble() * (tier.yMax - tier.yMin);
          final whiteHot = idx % 3 == 0;
          idx++;
          _spawnDeletionBubble(
            f,
            radius: 0.095 + _rng.nextDouble() * 0.135,
            offset: vm.Vector3(
              math.cos(angle) * startRadius,
              y,
              math.sin(angle) * startRadius,
            ),
            riseSpeed: rise,
            driftX: math.cos(angle) * outSpeed,
            driftZ: math.sin(angle) * outSpeed,
            life: 0.66 + _rng.nextDouble() * 0.24,
            whiteHot: whiteHot,
            colorOverride: _pickDeletionBubbleColor(f),
          );
        }
      }
    }
  }

  // ---- MAIN PER-FRAME TICK ----

  void update(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);
    elapsed += dt;
    stage.updateAmbient(elapsed);

    if (bannerTimer > 0 && !battleOver) {
      bannerTimer = (bannerTimer - dt).clamp(0.0, 10.0);
    }

    for (var i = popups.length - 1; i >= 0; i--) {
      popups[i].age += dt;
      if (popups[i].age > 1.1) popups.removeAt(i);
    }

    if (paused) return;

    if (!battleOver) {
      customGauge = (customGauge + dt / 6.5).clamp(0.0, 1.0);
      p1.exGauge = (p1.exGauge + dt * 0.032).clamp(0.0, 1.0);
      p2.exGauge = (p2.exGauge + dt * 0.030).clamp(0.0, 1.0);
    } else if (deathSequenceElapsed < deletionDuration) {
      deathSequenceElapsed = (deathSequenceElapsed + dt).clamp(0.0, deletionDuration);
      if (p1.isDefeated) _updateDeletionSequence(p1, dt);
      if (p2.isDefeated) _updateDeletionSequence(p2, dt);
    }

    _updateFighter(p1, dt);
    _updateFighter(p2, dt);

    if (!isLocalPvp && !battleOver) {
      _updateAi(dt);
    }

    _updateProjectiles(dt);
    _updateDelayedStrikes(dt);
    _updateVfx(dt);
    _updatePanels();
  }

  void _updateFighter(FighterState f, double dt) {
    f.moveCooldown = (f.moveCooldown - dt).clamp(0.0, 5.0);
    f.busterCooldown = (f.busterCooldown - dt).clamp(0.0, 5.0);
    f.busterRecoil = (f.busterRecoil - dt * 2.1).clamp(0.0, 1.0);
    f.swordSwing = (f.swordSwing - dt * 1.75).clamp(0.0, 1.0);
    f.hitFlash = (f.hitFlash - dt * 2.4).clamp(0.0, 1.0);
    f.landSquash = (f.landSquash - dt * 3.4).clamp(0.0, 1.0);
    if (f.barrierTimer > 0) {
      f.barrierTimer = (f.barrierTimer - dt).clamp(0.0, 5.0);
      if (f.barrierTimer <= 0) {
        f.barrierHp = 0;
      }
    }
    f.reflectorTimer = (f.reflectorTimer - dt).clamp(0.0, 5.0);
    f.stunTimer = (f.stunTimer - dt).clamp(0.0, 5.0);
    f.invulnTimer = (f.invulnTimer - dt).clamp(0.0, 5.0);

    if (f.charging && !f.isDefeated) {
      f.chargeTime = (f.chargeTime + dt).clamp(0.0, f.profile.stats.chargeDuration + 0.5);
    }

    final targetX = CyberArenaStage.colToX(f.col);
    final targetZ = CyberArenaStage.rowToZ(f.row);

    // Smooth, clearly readable 2nd-order spring dash physics so every step & lunge is visible
    const stiffness = 135.0;
    const damping = 20.5;
    final prevSpeed = math.sqrt(f.velX * f.velX + f.velZ * f.velZ);
    final ax = (targetX - f.visualX) * stiffness - f.velX * damping;
    final az = (targetZ - f.visualZ) * stiffness - f.velZ * damping;
    f.velX += ax * dt;
    f.velZ += az * dt;
    f.visualX += f.velX * dt;
    f.visualZ += f.velZ * dt;

    final speed = math.sqrt(f.velX * f.velX + f.velZ * f.velZ);
    // Soft landing absorption trigger when settling into a tile
    if (prevSpeed > 1.8 && speed <= 1.8) {
      f.landSquash = math.max(f.landSquash, 0.58);
    }
    f.moveDash = (speed / 5.2).clamp(0.0, 1.0);

    // Convert world spring velocity into fighter-local forward (+Z) and lateral (+X)
    final localVelForward = f.isPlayer1 ? f.velX : -f.velX;
    final localVelLateral = f.isPlayer1 ? -f.velZ : f.velZ;

    // Track opponent angle so head & shoulders naturally follow the rival across rows
    final opponent = f.isPlayer1 ? p2 : p1;
    final dxToOpp = opponent.visualX - f.visualX;
    final dzToOpp = opponent.visualZ - f.visualZ;
    final distX = f.isPlayer1 ? dxToOpp : -dxToOpp;
    final lateralZ = f.isPlayer1 ? -dzToOpp : dzToOpp;
    final opponentAngleYaw = math.atan2(lateralZ, math.max(0.8, distX.abs()));

    f.rig.root.position = vm.Vector3(f.visualX, 0.16, f.visualZ);
    f.rig.animate(
      time: elapsed,
      dt: dt,
      inCombat: true,
      busterRecoil: f.busterRecoil,
      swordSwing: f.swordSwing,
      hitFlash: f.hitFlash,
      chargeRatio: f.charging ? f.chargeRatio : 0.0,
      hasBarrier: f.barrierHp > 0,
      isReflector: f.reflectorTimer > 0,
      moveDash: f.moveDash,
      dashDirX: f.dashDirX,
      dashForward: f.dashForward,
      dashLateral: f.dashLateral,
      localVelForward: localVelForward,
      localVelLateral: localVelLateral,
      landSquash: f.landSquash,
      opponentAngleYaw: opponentAngleYaw,
      stunned: f.stunTimer > 0,
      defeated: f.isDefeated,
      deletionProgress: f.isDefeated
          ? (deathSequenceElapsed / 1.15).clamp(0.0, 1.0)
          : 0.0,
    );
  }

  void _updateAi(double dt) {
    if (p2.isDefeated || p2.stunTimer > 0) return;

    final speedFactor = 0.58 + aiDifficulty * 0.10;
    _aiMoveTimer -= dt * speedFactor;
    _aiFireTimer -= dt * speedFactor;
    // Chip timer ticks in real seconds (not accelerated by speedFactor) so CPU can't machine-gun chips
    _aiChipTimer -= dt;
    _aiDodgeCooldown = (_aiDodgeCooldown - dt).clamp(0.0, 5.0);

    // If CPU is out of chips, wait for the next Custom Select cycle (with a slow backup timer if player holds gauge)
    if (p2.chipQueue.isEmpty) {
      _aiChipReloadTimer -= dt;
      if (_aiChipReloadTimer <= 0) {
        final count = aiDifficulty >= 4 ? 2 : 1;
        for (var i = 0; i < count; i++) {
          if (p2.drawPile.isEmpty) _refillDrawPile(p2);
          p2.chipQueue.add(p2.drawPile.removeLast());
        }
        _aiChipReloadTimer = (13.0 - aiDifficulty * 0.7).clamp(9.0, 13.0);
        _aiChipTimer = math.max(_aiChipTimer, 2.4);
      }
    }

    // Human-like dodge chance with cooldown instead of 100% frame-perfect dodging
    final dangerRow = _projectiles.any(
      (p) => p.fromPlayer1 && p.row == p2.row && (p.x - p2.visualX).abs() < 2.9,
    );
    if (dangerRow && p2.moveCooldown <= 0 && _aiDodgeCooldown <= 0) {
      final dodgeChance = (0.14 + aiDifficulty * 0.08).clamp(0.16, 0.52);
      _aiDodgeCooldown = (1.8 - aiDifficulty * 0.15).clamp(1.0, 1.8);
      if (_rng.nextDouble() < dodgeChance) {
        final tryDir = _rng.nextBool() ? 1 : -1;
        moveFighter(p2, tryDir, 0);
        if (p2.moveCooldown <= 0) moveFighter(p2, -tryDir, 0);
        _aiMoveTimer = 0.72;
      }
    } else if (_aiMoveTimer <= 0) {
      // Align with P1's row or shift columns at a fair cadence
      if (p2.row != p1.row && _rng.nextDouble() < 0.58) {
        moveFighter(p2, p1.row > p2.row ? 1 : -1, 0);
      } else {
        final dCol = _rng.nextInt(3) - 1;
        final dRow = dCol == 0 ? (_rng.nextBool() ? 1 : -1) : 0;
        moveFighter(p2, dRow, dCol);
      }
      _aiMoveTimer = 0.78 + _rng.nextDouble() * 0.65;
    }

    if (_aiFireTimer <= 0) {
      if (p2.row == p1.row) {
        final charged = _rng.nextDouble() < (0.08 + aiDifficulty * 0.04);
        fireBuster(p2, charged: charged);
      }
      _aiFireTimer = 0.85 + _rng.nextDouble() * 0.65;
    }

    if (_aiChipTimer <= 0) {
      if (p2.exGauge >= 1.0) {
        useExAbility(p2);
        _aiChipTimer = (5.2 - aiDifficulty * 0.30).clamp(3.6, 5.2);
      } else if (p2.chipQueue.isNotEmpty) {
        useNextChip(p2);
        _aiChipTimer = (4.8 - aiDifficulty * 0.35).clamp(3.0, 4.8);
      }
    }
  }

  void _updateProjectiles(double dt) {
    final minZ = CyberArenaStage.rowToZ(0) - 0.3;
    final maxZ = CyberArenaStage.rowToZ(CyberArenaStage.rows - 1) + 0.3;

    for (var i = _projectiles.length - 1; i >= 0; i--) {
      final p = _projectiles[i];
      p.life -= dt;
      p.x += p.vx * dt;
      p.z += p.vz * dt;

      if (p.bounces > 0 && (p.z < minZ || p.z > maxZ)) {
        p.vz = -p.vz;
        p.z = p.z.clamp(minZ, maxZ);
        p.bounces--;
      }

      p.node.position = vm.Vector3(p.x, p.node.position.y, p.z);
      if (p.spinRate != 0) {
        p.spinAngle += p.spinRate * dt;
        p.node.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), p.spinAngle);
      }

      final target = p.fromPlayer1 ? p2 : p1;
      final attacker = p.fromPlayer1 ? p1 : p2;

      if (!p.hitTarget &&
          (p.x - target.visualX).abs() < 0.65 &&
          (p.z - target.visualZ).abs() < 0.68) {
        p.hitTarget = true;
        _dealDamage(attacker, target, p.damage);
        if (battleOver) return;
        if (p.crackPanel && _panelStates[target.row][target.col] == PanelState.normal) {
          _panelStates[target.row][target.col] = PanelState.cracked;
        }
        if (!p.piercing) {
          scene.root.remove(p.node);
          _projectiles.removeAt(i);
          continue;
        }
      }

      if (p.life <= 0 || p.x.abs() > 6.0) {
        scene.root.remove(p.node);
        _projectiles.removeAt(i);
      }
    }
  }

  void _updateDelayedStrikes(double dt) {
    if (_delayedStrikes.isEmpty) {
      if (_hasPanelWarnings) {
        for (var r = 0; r < CyberArenaStage.rows; r++) {
          for (var c = 0; c < CyberArenaStage.cols; c++) {
            _panelWarnings[r][c] = 0.0;
          }
        }
        _hasPanelWarnings = false;
      }
      return;
    }

    // Reset panel warnings before accumulating active strike telegraphs
    for (var r = 0; r < CyberArenaStage.rows; r++) {
      for (var c = 0; c < CyberArenaStage.cols; c++) {
        _panelWarnings[r][c] = 0.0;
      }
    }
    _hasPanelWarnings = true;

    for (var i = _delayedStrikes.length - 1; i >= 0; i--) {
      final s = _delayedStrikes[i];
      s.delay -= dt;
      final pulse = 0.45 + 0.55 * math.sin(elapsed * 26.0).abs();

      for (final t in s.tiles) {
        if (t.row >= 0 &&
            t.row < CyberArenaStage.rows &&
            t.col >= 0 &&
            t.col < CyberArenaStage.cols) {
          _panelWarnings[t.row][t.col] = math.max(_panelWarnings[t.row][t.col], pulse);
        }
      }

      if (s.delay <= 0) {
        final attacker = s.fromPlayer1 ? p1 : p2;
        _applyInstantTileHit(
          attacker,
          s.tiles,
          s.damage,
          s.color,
          crackPanel: s.crackPanel,
          stunSeconds: s.stunSeconds,
          vfxKind: s.vfxKind,
        );
        if (battleOver) return;
        _delayedStrikes.removeAt(i);
      }
    }
  }

  void _updateVfx(double dt) {
    for (var i = _vfxList.length - 1; i >= 0; i--) {
      final v = _vfxList[i];
      v.life -= dt;
      if (v.life <= 0) {
        (v.parentNode ?? scene.root).remove(v.node);
        _vfxList.removeAt(i);
        continue;
      }
      final t = (1.0 - (v.life / v.maxLife)).clamp(0.0, 1.0);
      if (v.isBubble) {
        final pos = v.node.position;
        // Smooth exponential ease-out outward radial dispersion + gentle buoyant float
        final radialEase = math.exp(-1.55 * t);
        v.node.position = vm.Vector3(
          pos.x + v.driftX * radialEase * dt,
          pos.y + v.riseSpeed * (0.75 + 0.35 * t) * dt,
          pos.z + v.driftZ * radialEase * dt,
        );
        // Distinct 360° radiating bubbles: snappy pop-in -> gentle swell -> smooth shrink to nothing
        final double bubbleScale;
        if (t < 0.14) {
          final p = t / 0.14;
          bubbleScale = 0.20 + 0.85 * math.sin(p * math.pi * 0.5);
        } else if (t < 0.56) {
          final p = (t - 0.14) / 0.42;
          bubbleScale = 1.05 + 0.18 * p + math.sin(t * 26.0) * 0.04;
        } else {
          final p = ((t - 0.56) / 0.44).clamp(0.0, 1.0);
          bubbleScale = (1.23 * math.pow(1.0 - p, 1.55)).clamp(0.02, 1.3);
        }
        v.node.scale = vm.Vector3.all(bubbleScale);
        continue;
      }
      if (v.startPos != null && v.endPos != null) {
        final sPos = v.startPos!;
        final ePos = v.endPos!;
        final x = sPos.x + (ePos.x - sPos.x) * t;
        final z = sPos.z + (ePos.z - sPos.z) * t;
        final y = sPos.y + (ePos.y - sPos.y) * t + math.sin(t * math.pi) * v.arcHeight;
        v.node.position = vm.Vector3(x, y, z);
      } else if (v.parentNode == null) {
        final pos = v.node.position;
        v.node.position = vm.Vector3(
          pos.x + v.moveSpeedX * dt,
          pos.y + v.riseSpeed * dt,
          pos.z,
        );
      }
      if (v.expandRate != 0) {
        final s = (1.0 + t * v.expandRate).clamp(0.1, 4.0);
        v.node.scale = vm.Vector3.all(s);
      }
      if (v.spinRate != 0) {
        v.node.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), t * v.spinRate);
      }
    }
  }

  void _updatePanels() {
    for (var r = 0; r < CyberArenaStage.rows; r++) {
      for (var c = 0; c < CyberArenaStage.cols; c++) {
        stage.panels[r][c].applyVisual(
          isPlayerSide: _ownerIsP1[r][c],
          state: _panelStates[r][c],
          warningIntensity: _panelWarnings[r][c],
        );
      }
    }
  }
}
