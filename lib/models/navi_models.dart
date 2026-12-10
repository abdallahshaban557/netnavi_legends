import 'dart:convert';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Converts an sRGB Flutter [Color] into a linear-space RGBA [vm.Vector4]
/// suitable for `flutter_scene` [PhysicallyBasedMaterial.baseColorFactor].
vm.Vector4 colorToLinearVec4(Color color, {double? alphaOverride}) {
  double toLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  return vm.Vector4(
    toLinear(color.r),
    toLinear(color.g),
    toLinear(color.b),
    alphaOverride ?? color.a,
  );
}

/// Converts an sRGB Flutter [Color] into an HDR linear emissive [vm.Vector4]
/// (values above 1.0 trigger bloom in `flutter_scene`).
vm.Vector4 colorToHdrVec4(Color color, {double intensity = 2.2}) {
  final lin = colorToLinearVec4(color);
  return vm.Vector4(
    lin.x * intensity,
    lin.y * intensity,
    lin.z * intensity,
    1.0,
  );
}

vm.Vector3 colorToLinearVec3(Color color) {
  final v = colorToLinearVec4(color);
  return vm.Vector3(v.x, v.y, v.z);
}

/// Elemental affinity following the classic Mega Man Battle Network triangle
/// plus Neutral and high-risk Cyber.
enum NaviElement {
  neutral('Neutral', 'NTR', Color(0xFF00D4FF), Color(0xFF1D6CE0), Icons.blur_on),
  heat('Heat', 'FIR', Color(0xFFFF5722), Color(0xFFC62828), Icons.local_fire_department),
  aqua('Aqua', 'AQA', Color(0xFF00E5FF), Color(0xFF0277BD), Icons.water_drop),
  elec('Elec', 'ELC', Color(0xFFFFEA00), Color(0xFFF57F17), Icons.bolt),
  wood('Wood', 'WOD', Color(0xFF00E676), Color(0xFF2E7D32), Icons.eco),
  cyber('Cyber', 'CYB', Color(0xFFE040FB), Color(0xFF6A1B9A), Icons.memory);

  const NaviElement(
    this.label,
    this.tag,
    this.glowColor,
    this.deepColor,
    this.icon,
  );

  final String label;
  final String tag;
  final Color glowColor;
  final Color deepColor;
  final IconData icon;

  /// Returns damage multiplier when an attack of `this` element hits [defender].
  /// Heat > Wood > Elec > Aqua > Heat (2.0x); Cyber deals 1.35x to all but takes 1.25x.
  double multiplierAgainst(NaviElement defender) {
    if (this == NaviElement.heat && defender == NaviElement.wood) return 2.0;
    if (this == NaviElement.wood && defender == NaviElement.elec) return 2.0;
    if (this == NaviElement.elec && defender == NaviElement.aqua) return 2.0;
    if (this == NaviElement.aqua && defender == NaviElement.heat) return 2.0;
    if (this == NaviElement.cyber) return 1.35;
    if (defender == NaviElement.cyber && this != NaviElement.neutral) return 1.25;
    return 1.0;
  }

  String get weaknessSummary => switch (this) {
        NaviElement.neutral => 'Balanced • No elemental weakness',
        NaviElement.heat => '2× vs Wood • Weak to Aqua',
        NaviElement.aqua => '2× vs Heat • Weak to Elec',
        NaviElement.elec => '2× vs Aqua • Weak to Wood',
        NaviElement.wood => '2× vs Elec • Weak to Heat',
        NaviElement.cyber => '1.35× to all • Takes 1.25× elemental',
      };
}

enum HelmetStyle {
  aeroFin('Aero Fin', 'Classic high-speed cyber crest'),
  samuraiCrest('Blade Crest', 'V-fin duel visor & horn'),
  cyberVisor('Cyber Visor', 'Wrap-around holographic HUD lens'),
  valkyrieCrown('Valkyrie', 'Twin winged emitter antennas'),
  stealthHood('Stealth Cowl', 'Angular shadow-ops helm');

  const HelmetStyle(this.label, this.description);
  final String label;
  final String description;
}

enum ChassisStyle {
  striker('Striker', 'Balanced agile NetNavi frame'),
  aegis('Aegis Heavy', 'Broad pauldrons & fortress chestplate'),
  phantom('Phantom', 'Slim low-profile stealth frame'),
  techCore('Tech Core', 'Exposed overdrive reactor chest');

  const ChassisStyle(this.label, this.description);
  final String label;
  final String description;
}

enum WeaponStyle {
  plasmaBuster('Plasma Buster', 'Iconic arm-mounted mega cannon'),
  beamBlade('Beam Saber', 'High-frequency forearm plasma blade'),
  twinGauntlets('Twin Gauntlets', 'Dual cyber-knuckle shock emitters'),
  railCannon('Rail Cannon', 'Twin-rail long-barrel sniper rig');

  const WeaponStyle(this.label, this.description);
  final String label;
  final String description;
}

enum BackModuleStyle {
  none('Streamlined', 'Clean minimalist backplate'),
  jetThrusters('Jet Thrusters', 'Twin angled plasma boosters'),
  holoWings('Holo Wings', 'Luminous hard-light data wings'),
  dataHalo('Data Halo', 'Orbiting cyber-ring & crystal nodes'),
  shieldCape('Aegis Mantle', 'Armored energy shoulder cloak');

  const BackModuleStyle(this.label, this.description);
  final String label;
  final String description;
}

enum NaviPersonality {
  tactical('Tactical', 'Analytical, calm, mission-focused advisor'),
  cheerful('Cheerful', 'Upbeat, loyal, encouraging NetPartner'),
  stoic('Stoic', 'Sharp, disciplined, honor-bound duelist'),
  rebel('Rebel', 'Bold, witty, high-voltage street hacker');

  const NaviPersonality(this.label, this.description);
  final String label;
  final String description;
}

enum ExAbility {
  cyberSlash(
    'Cyber Cross Slash',
    'Unleashes a wide 3-row sweeping plasma blade wave across enemy territory.',
    140,
    Icons.flash_on,
  ),
  plasmaOverdrive(
    'Plasma Overdrive',
    'Fires a rapid 3-round piercing mega-buster salvo down your lane.',
    150,
    Icons.double_arrow,
  ),
  aegisMatrix(
    'Aegis Matrix',
    'Restores 120 HP, deploys a 100-HP holo barrier, and blasts the front column.',
    90,
    Icons.shield,
  ),
  voltStorm(
    'Volt Matrix Storm',
    'Calls down 4 targeted lightning pillars across enemy panels with brief stun.',
    160,
    Icons.electric_bolt,
  ),
  novaColumn(
    'Elemental Nova',
    'Erupts an elemental shockwave across the opponent\'s entire column & cracks panels.',
    155,
    Icons.whatshot,
  );

  const ExAbility(this.label, this.description, this.basePower, this.icon);
  final String label;
  final String description;
  final int basePower;
  final IconData icon;
}

/// NaviCust-style stat allocation with a shared Memory Point budget.
class NaviStats {
  const NaviStats({
    this.hpLevel = 3,
    this.attack = 3,
    this.rapid = 3,
    this.charge = 3,
    this.mobility = 2,
  });

  static const int maxPoints = 15;

  final int hpLevel; // 1..5 -> 300..700 HP
  final int attack; // 1..5 -> buster base damage
  final int rapid; // 1..5 -> fire rate
  final int charge; // 1..5 -> charge speed
  final int mobility; // 1..5 -> panel dash cooldown

  int get totalPoints => hpLevel + attack + rapid + charge + mobility;
  int get remainingPoints => maxPoints - totalPoints;

  int get maxHp => 250 + hpLevel * 90; // 340..700
  int get busterDamage => 8 + attack * 4; // 12..28
  int get chargeShotDamage => 35 + attack * 15; // 50..110
  double get busterCooldown => (0.34 - rapid * 0.042).clamp(0.12, 0.34);
  double get chargeDuration => (1.55 - charge * 0.21).clamp(0.45, 1.55);
  double get moveCooldown => (0.24 - mobility * 0.032).clamp(0.08, 0.24);

  NaviStats copyWith({
    int? hpLevel,
    int? attack,
    int? rapid,
    int? charge,
    int? mobility,
  }) {
    return NaviStats(
      hpLevel: (hpLevel ?? this.hpLevel).clamp(1, 5),
      attack: (attack ?? this.attack).clamp(1, 5),
      rapid: (rapid ?? this.rapid).clamp(1, 5),
      charge: (charge ?? this.charge).clamp(1, 5),
      mobility: (mobility ?? this.mobility).clamp(1, 5),
    );
  }

  Map<String, dynamic> toJson() => {
        'hp': hpLevel,
        'atk': attack,
        'rpd': rapid,
        'chg': charge,
        'mob': mobility,
      };

  factory NaviStats.fromJson(Map<String, dynamic> json) => NaviStats(
        hpLevel: ((json['hp'] as num?)?.toInt() ?? 3).clamp(1, 5),
        attack: ((json['atk'] as num?)?.toInt() ?? 3).clamp(1, 5),
        rapid: ((json['rpd'] as num?)?.toInt() ?? 3).clamp(1, 5),
        charge: ((json['chg'] as num?)?.toInt() ?? 3).clamp(1, 5),
        mobility: ((json['mob'] as num?)?.toInt() ?? 2).clamp(1, 5),
      );
}

class NetNaviProfile {
  const NetNaviProfile({
    required this.id,
    required this.name,
    required this.operatorName,
    required this.element,
    required this.helmet,
    required this.chassis,
    required this.weapon,
    required this.backModule,
    required this.personality,
    required this.exAbility,
    required this.primaryColorValue,
    required this.secondaryColorValue,
    required this.glowColorValue,
    this.metallic = 0.62,
    this.roughness = 0.28,
    this.stats = const NaviStats(),
    required this.chipFolder,
    this.isPreset = false,
    this.title = 'Custom NetNavi',
  });

  final String id;
  final String name;
  final String operatorName;
  final NaviElement element;
  final HelmetStyle helmet;
  final ChassisStyle chassis;
  final WeaponStyle weapon;
  final BackModuleStyle backModule;
  final NaviPersonality personality;
  final ExAbility exAbility;
  final int primaryColorValue;
  final int secondaryColorValue;
  final int glowColorValue;
  final double metallic;
  final double roughness;
  final NaviStats stats;
  final List<String> chipFolder; // List of BattleChip IDs (12 chips)
  final bool isPreset;
  final String title;

  Color get primaryColor => Color(primaryColorValue);
  Color get secondaryColor => Color(secondaryColorValue);
  Color get glowColor => Color(glowColorValue);

  NetNaviProfile copyWith({
    String? id,
    String? name,
    String? operatorName,
    NaviElement? element,
    HelmetStyle? helmet,
    ChassisStyle? chassis,
    WeaponStyle? weapon,
    BackModuleStyle? backModule,
    NaviPersonality? personality,
    ExAbility? exAbility,
    int? primaryColorValue,
    int? secondaryColorValue,
    int? glowColorValue,
    double? metallic,
    double? roughness,
    NaviStats? stats,
    List<String>? chipFolder,
    bool? isPreset,
    String? title,
  }) {
    return NetNaviProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      operatorName: operatorName ?? this.operatorName,
      element: element ?? this.element,
      helmet: helmet ?? this.helmet,
      chassis: chassis ?? this.chassis,
      weapon: weapon ?? this.weapon,
      backModule: backModule ?? this.backModule,
      personality: personality ?? this.personality,
      exAbility: exAbility ?? this.exAbility,
      primaryColorValue: primaryColorValue ?? this.primaryColorValue,
      secondaryColorValue: secondaryColorValue ?? this.secondaryColorValue,
      glowColorValue: glowColorValue ?? this.glowColorValue,
      metallic: (metallic ?? this.metallic).clamp(0.0, 1.0),
      roughness: (roughness ?? this.roughness).clamp(0.08, 0.95),
      stats: stats ?? this.stats,
      chipFolder: chipFolder ?? this.chipFolder,
      isPreset: isPreset ?? this.isPreset,
      title: title ?? this.title,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        'op': operatorName,
        'el': element.index,
        'hl': helmet.index,
        'ch': chassis.index,
        'wp': weapon.index,
        'bk': backModule.index,
        'ps': personality.index,
        'ex': exAbility.index,
        'c1': primaryColorValue,
        'c2': secondaryColorValue,
        'cg': glowColorValue,
        'mt': double.parse(metallic.toStringAsFixed(2)),
        'rg': double.parse(roughness.toStringAsFixed(2)),
        'st': stats.toJson(),
        'fl': chipFolder,
        'tt': title,
      };

  factory NetNaviProfile.fromJson(Map<String, dynamic> json) {
    T enumAt<T>(List<T> values, Object? raw, T fallback) {
      final idx = (raw as num?)?.toInt();
      if (idx == null || idx < 0 || idx >= values.length) return fallback;
      return values[idx];
    }

    return NetNaviProfile(
      id: (json['id'] as String?) ?? 'navi_${DateTime.now().millisecondsSinceEpoch}',
      name: (json['n'] as String?)?.trim().isNotEmpty == true
          ? json['n'] as String
          : 'Cyber.EXE',
      operatorName: (json['op'] as String?)?.trim().isNotEmpty == true
          ? json['op'] as String
          : 'NetOp',
      element: enumAt(NaviElement.values, json['el'], NaviElement.neutral),
      helmet: enumAt(HelmetStyle.values, json['hl'], HelmetStyle.aeroFin),
      chassis: enumAt(ChassisStyle.values, json['ch'], ChassisStyle.striker),
      weapon: enumAt(WeaponStyle.values, json['wp'], WeaponStyle.plasmaBuster),
      backModule: enumAt(BackModuleStyle.values, json['bk'], BackModuleStyle.jetThrusters),
      personality: enumAt(NaviPersonality.values, json['ps'], NaviPersonality.cheerful),
      exAbility: enumAt(ExAbility.values, json['ex'], ExAbility.plasmaOverdrive),
      primaryColorValue: (json['c1'] as num?)?.toInt() ?? 0xFF1565C0,
      secondaryColorValue: (json['c2'] as num?)?.toInt() ?? 0xFF0D2547,
      glowColorValue: (json['cg'] as num?)?.toInt() ?? 0xFF00E5FF,
      metallic: ((json['mt'] as num?)?.toDouble() ?? 0.62).clamp(0.0, 1.0),
      roughness: ((json['rg'] as num?)?.toDouble() ?? 0.28).clamp(0.08, 0.95),
      stats: json['st'] is Map<String, dynamic>
          ? NaviStats.fromJson(json['st'] as Map<String, dynamic>)
          : const NaviStats(),
      chipFolder: (json['fl'] as List?)?.map((e) => e.toString()).toList() ??
          defaultStarterFolder,
      title: (json['tt'] as String?) ?? 'Custom NetNavi',
    );
  }

  /// Encodes this Navi into a portable `NAVI1:` DNA Share Code for PvP battles!
  String toShareCode() {
    final raw = utf8.encode(jsonEncode(toJson()));
    return 'NAVI1:${base64UrlEncode(raw)}';
  }

  /// Decodes a `NAVI1:` DNA Share Code shared by another player.
  static NetNaviProfile? tryFromShareCode(String code) {
    try {
      final cleaned = code.trim();
      final payload = cleaned.startsWith('NAVI1:')
          ? cleaned.substring(6).trim()
          : cleaned;
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final map = jsonDecode(decoded);
      if (map is! Map<String, dynamic>) return null;
      return NetNaviProfile.fromJson(map).copyWith(
        id: 'imported_${DateTime.now().millisecondsSinceEpoch}',
        isPreset: false,
      );
    } catch (_) {
      return null;
    }
  }

  static const List<String> defaultStarterFolder = [
    'cannon',
    'cannon',
    'wide_sword',
    'long_sword',
    'area_grab',
    'fire_tower',
    'aqua_wave',
    'elec_pulse',
    'recover_80',
    'barrier',
    'air_hoc',
    'cyber_blade',
  ];

  static NetNaviProfile defaultStarter() => const NetNaviProfile(
        id: 'starter_aero',
        name: 'Aero.EXE',
        operatorName: 'NetOp',
        element: NaviElement.neutral,
        helmet: HelmetStyle.aeroFin,
        chassis: ChassisStyle.striker,
        weapon: WeaponStyle.plasmaBuster,
        backModule: BackModuleStyle.jetThrusters,
        personality: NaviPersonality.cheerful,
        exAbility: ExAbility.plasmaOverdrive,
        primaryColorValue: 0xFF1565C0,
        secondaryColorValue: 0xFF0A1D3D,
        glowColorValue: 0xFF00E5FF,
        metallic: 0.64,
        roughness: 0.25,
        stats: NaviStats(
          hpLevel: 3,
          attack: 3,
          rapid: 3,
          charge: 3,
          mobility: 3,
        ),
        chipFolder: defaultStarterFolder,
        title: 'Starter Cyber Partner',
      );
}
