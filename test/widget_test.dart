import 'package:flutter_test/flutter_test.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';

void main() {
  test('Navi DNA Share Code encodes and decodes full custom NetNavi profile', () {
    final custom = NetNaviProfile.defaultStarter().copyWith(
      name: 'VoltZero.EXE',
      operatorName: 'Lan',
      helmet: HelmetStyle.valkyrieCrown,
      chassis: ChassisStyle.techCore,
      weapon: WeaponStyle.beamBlade,
      backModule: BackModuleStyle.holoWings,
      personality: NaviPersonality.rebel,
      exAbility: ExAbility.voltStorm,
      primaryColorValue: 0xFFFFC107,
      stats: const NaviStats(hpLevel: 4, attack: 4, rapid: 3, charge: 2, mobility: 2),
    );

    final shareCode = custom.toShareCode();
    expect(shareCode.startsWith('NAVI1:'), isTrue);

    final decoded = NetNaviProfile.tryFromShareCode(shareCode);
    expect(decoded, isNotNull);
    expect(decoded!.name, 'VoltZero.EXE');
    expect(decoded.operatorName, 'Lan');
    expect(decoded.helmet, HelmetStyle.valkyrieCrown);
    expect(decoded.chassis, ChassisStyle.techCore);
    expect(decoded.weapon, WeaponStyle.beamBlade);
    expect(decoded.backModule, BackModuleStyle.holoWings);
    expect(decoded.exAbility, ExAbility.voltStorm);
    expect(decoded.stats.maxHp, custom.stats.maxHp);
  });

  test('Battle Chip code compatibility follows Battle Network rules', () {
    final cannonA = BattleChipCatalog.byId('cannon'); // code A
    final fireA = BattleChipCatalog.byId('fire_tower'); // code A
    final aquaB = BattleChipCatalog.byId('aqua_wave'); // code B
    final areaStar = BattleChipCatalog.byId('area_grab'); // code *

    expect(BattleChipCatalog.canSelectTogether(fireA, [cannonA]), isTrue);
    expect(BattleChipCatalog.canSelectTogether(aquaB, [cannonA]), isFalse);
    expect(BattleChipCatalog.canSelectTogether(areaStar, [cannonA]), isTrue);
    expect(BattleChipCatalog.canSelectTogether(fireA, [areaStar]), isTrue);
  });

  test('NaviStats memory budget enforces max points and derived stats', () {
    const stats = NaviStats(hpLevel: 5, attack: 4, rapid: 2, charge: 2, mobility: 2);
    expect(stats.totalPoints, 15);
    expect(stats.remainingPoints, 0);
    expect(stats.maxHp, 700);
    expect(stats.chargeShotDamage, greaterThan(stats.busterDamage));
  });
}
