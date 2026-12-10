import 'package:material_ui/material_ui.dart';
import 'package:netnavi_legends/models/navi_models.dart';

enum ChipRarity {
  standard('STD', Color(0xFF4FC3F7)),
  mega('MEGA', Color(0xFF00E676)),
  giga('GIGA', Color(0xFFFF5252));

  const ChipRarity(this.label, this.color);
  final String label;
  final Color color;
}

enum ChipKind {
  projectile,
  wideSword,
  longSword,
  crossBlade,
  areaGrab,
  fireTower,
  aquaWave,
  elecPulse,
  woodTornado,
  recover,
  barrier,
  reflector,
  airHoc,
  crackerBomb,
  meteorRain,
  neoLaser,
}

class BattleChip {
  const BattleChip({
    required this.id,
    required this.name,
    required this.code,
    required this.accentColor,
    required this.rarity,
    required this.kind,
    required this.damage,
    required this.description,
    required this.icon,
    this.costZenny = 0,
    this.unlockedByDefault = true,
  });

  final String id;
  final String name;
  final String code; // 'A', 'B', 'C', 'S', '*'
  final Color accentColor;
  final ChipRarity rarity;
  final ChipKind kind;
  final int damage;
  final String description;
  final IconData icon;
  final int costZenny;
  final bool unlockedByDefault;

  /// Short human-readable range badge displayed in Folder, Shop, and Battle Chip Select.
  String get rangeLabel => switch (kind) {
        ChipKind.projectile => 'FULL ROW',
        ChipKind.wideSword => '1×3 FRONT',
        ChipKind.longSword => '2 AHEAD',
        ChipKind.crossBlade => 'CROSS 2×3',
        ChipKind.areaGrab => 'FRONT COL',
        ChipKind.fireTower => 'FULL ROW',
        ChipKind.aquaWave => 'FULL ROW',
        ChipKind.elecPulse => 'LOCK-ON',
        ChipKind.woodTornado => '2 AHEAD',
        ChipKind.recover => 'SELF',
        ChipKind.barrier => 'SELF (3s)',
        ChipKind.reflector => 'SELF (1.4s)',
        ChipKind.airHoc => 'ZIGZAG',
        ChipKind.crackerBomb => '3 AHEAD (1×3)',
        ChipKind.meteorRain => 'ENEMY FIELD',
        ChipKind.neoLaser => 'FULL ROW',
      };

  /// Whether this chip targets the user's own tile (self heal / shield / counter).
  bool get isSelfRange =>
      kind == ChipKind.recover ||
      kind == ChipKind.barrier ||
      kind == ChipKind.reflector;

  /// Whether this chip locks directly onto the opponent's tile anywhere on the grid.
  bool get isLockOnRange => kind == ChipKind.elecPulse;

  /// Relative hit tiles on a 3-row × 5-col tactical range diagram where the
  /// player's Navi stands at `(row: 1, col: 0)` facing right (`+col`).
  Set<(int, int)> get rangePreviewCells => switch (kind) {
        ChipKind.projectile ||
        ChipKind.fireTower ||
        ChipKind.aquaWave ||
        ChipKind.neoLaser =>
          const {(1, 1), (1, 2), (1, 3), (1, 4)},
        ChipKind.wideSword => const {(0, 1), (1, 1), (2, 1)},
        ChipKind.longSword => const {(1, 1), (1, 2)},
        ChipKind.crossBlade => const {(0, 1), (1, 1), (2, 1), (1, 2)},
        ChipKind.areaGrab => const {(0, 2), (1, 2), (2, 2)},
        ChipKind.elecPulse => const {(1, 3)},
        ChipKind.woodTornado => const {(1, 2)},
        ChipKind.recover || ChipKind.barrier || ChipKind.reflector =>
          const {(1, 0)},
        ChipKind.airHoc => const {(0, 2), (1, 1), (1, 3), (2, 2), (2, 4)},
        ChipKind.crackerBomb => const {(0, 3), (1, 3), (2, 3)},
        ChipKind.meteorRain => const {
            (0, 2),
            (0, 4),
            (1, 3),
            (2, 2),
            (2, 4),
          },
      };
}

/// Complete Mega Man Battle Network-inspired chip library.
class BattleChipCatalog {
  static const List<BattleChip> all = [
    BattleChip(
      id: 'cannon',
      name: 'Cannon',
      code: 'A',
      accentColor: Color(0xFF00D4FF),
      rarity: ChipRarity.standard,
      kind: ChipKind.projectile,
      damage: 65,
      description: 'High-velocity cyber cannon shell down your current row.',
      icon: Icons.rocket_launch,
    ),
    BattleChip(
      id: 'hi_cannon',
      name: 'HiCannon',
      code: 'B',
      accentColor: Color(0xFF40C4FF),
      rarity: ChipRarity.standard,
      kind: ChipKind.projectile,
      damage: 105,
      description: 'Overcharged heavy cannon round with piercing recoil.',
      icon: Icons.gps_fixed,
      costZenny: 200,
      unlockedByDefault: false,
    ),
    BattleChip(
      id: 'wide_sword',
      name: 'WideSword',
      code: 'S',
      accentColor: Color(0xFF00E5FF),
      rarity: ChipRarity.standard,
      kind: ChipKind.wideSword,
      damage: 90,
      description: 'Sweeps all 3 vertical panels directly in front of your Navi.',
      icon: Icons.carpenter,
    ),
    BattleChip(
      id: 'long_sword',
      name: 'LongSword',
      code: 'S',
      accentColor: Color(0xFF69F0AE),
      rarity: ChipRarity.standard,
      kind: ChipKind.longSword,
      damage: 95,
      description: 'Extends a 2-tile deep plasma blade straight ahead.',
      icon: Icons.straighten,
    ),
    BattleChip(
      id: 'cyber_blade',
      name: 'CyberBlade',
      code: 'S',
      accentColor: Color(0xFFE040FB),
      rarity: ChipRarity.mega,
      kind: ChipKind.crossBlade,
      damage: 135,
      description: 'Unleashes a wide + deep cross-cleave of neon plasma.',
      icon: Icons.auto_fix_high,
    ),
    BattleChip(
      id: 'area_grab',
      name: 'AreaGrab',
      code: '*',
      accentColor: Color(0xFF00D4FF),
      rarity: ChipRarity.standard,
      kind: ChipKind.areaGrab,
      damage: 25,
      description: 'Claims the opponent\'s front column of panels for your territory!',
      icon: Icons.grid_on,
    ),
    BattleChip(
      id: 'fire_tower',
      name: 'FireTower',
      code: 'A',
      accentColor: Color(0xFFFF5722),
      rarity: ChipRarity.standard,
      kind: ChipKind.fireTower,
      damage: 85,
      description: 'Blazing magma pillar surges down the row and cracks panels.',
      icon: Icons.local_fire_department,
    ),
    BattleChip(
      id: 'aqua_wave',
      name: 'AquaWave',
      code: 'B',
      accentColor: Color(0xFF00E5FF),
      rarity: ChipRarity.standard,
      kind: ChipKind.aquaWave,
      damage: 85,
      description: 'Piercing hydro-wave that splashes across the full enemy row.',
      icon: Icons.waves,
    ),
    BattleChip(
      id: 'elec_pulse',
      name: 'ElecPulse',
      code: 'C',
      accentColor: Color(0xFFFFEA00),
      rarity: ChipRarity.standard,
      kind: ChipKind.elecPulse,
      damage: 80,
      description: 'Strikes the enemy\'s tile with a paralyzing volt bolt (0.8s stun).',
      icon: Icons.bolt,
    ),
    BattleChip(
      id: 'wood_tornado',
      name: 'WoodTornado',
      code: 'A',
      accentColor: Color(0xFF00E676),
      rarity: ChipRarity.standard,
      kind: ChipKind.woodTornado,
      damage: 110,
      description: 'Summons a razor leaf cyclone 2 panels ahead.',
      icon: Icons.cyclone,
      costZenny: 180,
      unlockedByDefault: false,
    ),
    BattleChip(
      id: 'recover_80',
      name: 'Recover80',
      code: '*',
      accentColor: Color(0xFF00E676),
      rarity: ChipRarity.standard,
      kind: ChipKind.recover,
      damage: 80,
      description: 'Restores 80 HP with emerald cyber-repair pulses.',
      icon: Icons.favorite,
    ),
    BattleChip(
      id: 'recover_150',
      name: 'Recover150',
      code: '*',
      accentColor: Color(0xFF00E676),
      rarity: ChipRarity.mega,
      kind: ChipKind.recover,
      damage: 150,
      description: 'Major system restoration recovering 150 HP immediately.',
      icon: Icons.health_and_safety,
      costZenny: 320,
      unlockedByDefault: false,
    ),
    BattleChip(
      id: 'barrier',
      name: 'HoloBarrier',
      code: '*',
      accentColor: Color(0xFF00E5FF),
      rarity: ChipRarity.standard,
      kind: ChipKind.barrier,
      damage: 90,
      description: 'Deploys a 90-HP translucent hexagonal force dome.',
      icon: Icons.shield,
    ),
    BattleChip(
      id: 'reflector',
      name: 'Reflector',
      code: 'C',
      accentColor: Color(0xFFE040FB),
      rarity: ChipRarity.mega,
      kind: ChipKind.reflector,
      damage: 110,
      description: 'Counters incoming attacks for 1.4s with a 110-DMG shockwave!',
      icon: Icons.security,
      costZenny: 280,
      unlockedByDefault: false,
    ),
    BattleChip(
      id: 'air_hoc',
      name: 'AirHoc',
      code: 'B',
      accentColor: Color(0xFFFFD600),
      rarity: ChipRarity.standard,
      kind: ChipKind.airHoc,
      damage: 75,
      description: 'High-speed cyber disc ricocheting diagonally across enemy tiles.',
      icon: Icons.sports_hockey,
    ),
    BattleChip(
      id: 'cracker_bomb',
      name: 'CrackerBomb',
      code: 'C',
      accentColor: Color(0xFFFF7043),
      rarity: ChipRarity.standard,
      kind: ChipKind.crackerBomb,
      damage: 95,
      description: 'Lobs a cluster charge 3 tiles ahead, cracking adjacent panels.',
      icon: Icons.crisis_alert,
      costZenny: 220,
      unlockedByDefault: false,
    ),
    BattleChip(
      id: 'meteor_rain',
      name: 'MeteorRain',
      code: 'M',
      accentColor: Color(0xFFFF5252),
      rarity: ChipRarity.giga,
      kind: ChipKind.meteorRain,
      damage: 175,
      description: 'GIGA CHIP: Calls 5 orbital plasma meteors across enemy panels!',
      icon: Icons.auto_awesome,
      costZenny: 500,
      unlockedByDefault: false,
    ),
    BattleChip(
      id: 'neo_laser',
      name: 'NeoLaser',
      code: 'N',
      accentColor: Color(0xFFE040FB),
      rarity: ChipRarity.giga,
      kind: ChipKind.neoLaser,
      damage: 185,
      description: 'GIGA CHIP: Fires a continuous full-row hyper-beam of pure data.',
      icon: Icons.highlight,
      costZenny: 550,
      unlockedByDefault: false,
    ),
  ];

  static BattleChip byId(String id) {
    for (final chip in all) {
      if (chip.id == id) return chip;
    }
    return all.first;
  }

  static List<String> get defaultUnlockedIds =>
      all.where((c) => c.unlockedByDefault).map((c) => c.id).toList();

  /// Checks whether [candidate] can be selected alongside [alreadySelected]
  /// following authentic Battle Network chip-code rules (same letter code,
  /// `*` wildcard, or identical chip name).
  static bool canSelectTogether(
    BattleChip candidate,
    List<BattleChip> alreadySelected,
  ) {
    if (alreadySelected.isEmpty) return true;
    if (alreadySelected.length >= 5) return false;
    if (candidate.code == '*') return true;

    final allSameName = alreadySelected.every((c) => c.id == candidate.id);
    if (allSameName) return true;

    final lockedCodes = alreadySelected
        .map((c) => c.code)
        .where((code) => code != '*')
        .toSet();
    if (lockedCodes.isEmpty) return true;
    return lockedCodes.length == 1 && lockedCodes.contains(candidate.code);
  }
}

/// Curated Rival NetNavis for the NetBattle League Arena.
class RivalLeague {
  static const List<({NetNaviProfile navi, int tier, int rewardZenny, String tagline})>
      rivals = [
    (
      tier: 1,
      rewardZenny: 120,
      tagline: 'Speed-blade duelist of the ACDC Cyber-Square.',
      navi: NetNaviProfile(
        id: 'rival_protoedge',
        name: 'ProtoEdge.EXE',
        operatorName: 'Chaud-AI',
        helmet: HelmetStyle.samuraiCrest,
        chassis: ChassisStyle.striker,
        weapon: WeaponStyle.beamBlade,
        backModule: BackModuleStyle.shieldCape,
        personality: NaviPersonality.stoic,
        exAbility: ExAbility.cyberSlash,
        primaryColorValue: 0xFFD50000,
        secondaryColorValue: 0xFF212121,
        glowColorValue: 0xFF00FF88,
        metallic: 0.72,
        roughness: 0.22,
        stats: NaviStats(hpLevel: 2, attack: 3, rapid: 3, charge: 2, mobility: 3),
        chipFolder: [
          'wide_sword',
          'long_sword',
          'cannon',
          'area_grab',
          'cyber_blade',
          'reflector',
          'air_hoc',
          'cannon',
          'wide_sword',
          'recover_80',
          'barrier',
          'long_sword',
        ],
        isPreset: true,
        title: 'Tier 1 • Crimson Blade Duelist',
      ),
    ),
    (
      tier: 2,
      rewardZenny: 180,
      tagline: 'Superheated magma-core Navi guarding the Oven Net.',
      navi: NetNaviProfile(
        id: 'rival_pyrocore',
        name: 'PyroCore.EXE',
        operatorName: 'Match-AI',
        helmet: HelmetStyle.valkyrieCrown,
        chassis: ChassisStyle.aegis,
        weapon: WeaponStyle.plasmaBuster,
        backModule: BackModuleStyle.jetThrusters,
        personality: NaviPersonality.rebel,
        exAbility: ExAbility.novaColumn,
        primaryColorValue: 0xFFFF5722,
        secondaryColorValue: 0xFF3E1608,
        glowColorValue: 0xFFFFD600,
        metallic: 0.55,
        roughness: 0.32,
        stats: NaviStats(hpLevel: 3, attack: 4, rapid: 2, charge: 3, mobility: 2),
        chipFolder: [
          'fire_tower',
          'fire_tower',
          'cracker_bomb',
          'hi_cannon',
          'area_grab',
          'meteor_rain',
          'barrier',
          'cannon',
          'fire_tower',
          'recover_80',
          'wide_sword',
          'cracker_bomb',
        ],
        isPreset: true,
        title: 'Tier 2 • Thermal Overdrive',
      ),
    ),
    (
      tier: 3,
      rewardZenny: 240,
      tagline: 'Tidal fortress sentinel patrolling WaterWorks Net.',
      navi: NetNaviProfile(
        id: 'rival_aquaknight',
        name: 'AquaKnight.EXE',
        operatorName: 'Maddy-AI',
        helmet: HelmetStyle.cyberVisor,
        chassis: ChassisStyle.aegis,
        weapon: WeaponStyle.twinGauntlets,
        backModule: BackModuleStyle.dataHalo,
        personality: NaviPersonality.tactical,
        exAbility: ExAbility.aegisMatrix,
        primaryColorValue: 0xFF00ACC1,
        secondaryColorValue: 0xFF0A2438,
        glowColorValue: 0xFF80F8FF,
        metallic: 0.78,
        roughness: 0.18,
        stats: NaviStats(hpLevel: 4, attack: 3, rapid: 3, charge: 3, mobility: 2),
        chipFolder: [
          'aqua_wave',
          'aqua_wave',
          'recover_150',
          'barrier',
          'air_hoc',
          'area_grab',
          'reflector',
          'hi_cannon',
          'aqua_wave',
          'recover_80',
          'wide_sword',
          'barrier',
        ],
        isPreset: true,
        title: 'Tier 3 • Hydro Aegis Sentinel',
      ),
    ),
    (
      tier: 4,
      rewardZenny: 320,
      tagline: 'High-voltage interceptor from the SciLab Power Grid.',
      navi: NetNaviProfile(
        id: 'rival_voltvalkyrie',
        name: 'VoltValkyrie.EXE',
        operatorName: 'Tesla-AI',
        helmet: HelmetStyle.valkyrieCrown,
        chassis: ChassisStyle.phantom,
        weapon: WeaponStyle.railCannon,
        backModule: BackModuleStyle.holoWings,
        personality: NaviPersonality.tactical,
        exAbility: ExAbility.voltStorm,
        primaryColorValue: 0xFFFFC107,
        secondaryColorValue: 0xFF1A1F36,
        glowColorValue: 0xFF00F0FF,
        metallic: 0.80,
        roughness: 0.20,
        stats: NaviStats(hpLevel: 3, attack: 4, rapid: 4, charge: 4, mobility: 4),
        chipFolder: [
          'elec_pulse',
          'elec_pulse',
          'hi_cannon',
          'air_hoc',
          'area_grab',
          'neo_laser',
          'cyber_blade',
          'barrier',
          'elec_pulse',
          'recover_80',
          'long_sword',
          'reflector',
        ],
        isPreset: true,
        title: 'Tier 4 • Arc Lightning Ace',
      ),
    ),
    (
      tier: 5,
      rewardZenny: 480,
      tagline: 'Apex Undernet phantom wielding dark cyber-code.',
      navi: NetNaviProfile(
        id: 'rival_shadowzero',
        name: 'ShadowZero.EXE',
        operatorName: 'Undernet',
        helmet: HelmetStyle.stealthHood,
        chassis: ChassisStyle.techCore,
        weapon: WeaponStyle.beamBlade,
        backModule: BackModuleStyle.holoWings,
        personality: NaviPersonality.stoic,
        exAbility: ExAbility.cyberSlash,
        primaryColorValue: 0xFF2B1055,
        secondaryColorValue: 0xFF0D0817,
        glowColorValue: 0xFFFF2E93,
        metallic: 0.88,
        roughness: 0.16,
        stats: NaviStats(hpLevel: 5, attack: 5, rapid: 4, charge: 4, mobility: 4),
        chipFolder: [
          'cyber_blade',
          'neo_laser',
          'meteor_rain',
          'area_grab',
          'reflector',
          'elec_pulse',
          'wide_sword',
          'long_sword',
          'recover_150',
          'barrier',
          'hi_cannon',
          'air_hoc',
        ],
        isPreset: true,
        title: 'Tier 5 • Undernet Sovereign',
      ),
    ),
  ];
}
