import 'package:flutter_test/flutter_test.dart';
import 'package:netnavi_legends/models/assistant_models.dart';
import 'package:netnavi_legends/models/battle_chips.dart';
import 'package:netnavi_legends/models/navi_models.dart';

void main() {
  test('Navi DNA Share Code encodes and decodes full custom NetNavi profile', () {
    final custom = NetNaviProfile.defaultStarter().copyWith(
      name: 'VoltZero.EXE',
      operatorName: 'Lan',
      element: NaviElement.elec,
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
    expect(decoded.element, NaviElement.elec);
    expect(decoded.helmet, HelmetStyle.valkyrieCrown);
    expect(decoded.chassis, ChassisStyle.techCore);
    expect(decoded.weapon, WeaponStyle.beamBlade);
    expect(decoded.backModule, BackModuleStyle.holoWings);
    expect(decoded.exAbility, ExAbility.voltStorm);
    expect(decoded.stats.maxHp, custom.stats.maxHp);
  });

  test('Elemental advantage triangle deals 2x super-effective damage', () {
    expect(NaviElement.heat.multiplierAgainst(NaviElement.wood), 2.0);
    expect(NaviElement.wood.multiplierAgainst(NaviElement.elec), 2.0);
    expect(NaviElement.elec.multiplierAgainst(NaviElement.aqua), 2.0);
    expect(NaviElement.aqua.multiplierAgainst(NaviElement.heat), 2.0);
    expect(NaviElement.neutral.multiplierAgainst(NaviElement.heat), 1.0);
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

  test('PET Assistant Brain handles task, note, focus, and calc commands', () {
    final navi = NetNaviProfile.defaultStarter();

    final taskRes = NaviAssistantBrain.respond(
      input: 'add task defeat ShadowZero',
      navi: navi,
      tasks: const [],
      notes: const [],
      zenny: 350,
      wins: 2,
      losses: 0,
      rank: 'C-RANK',
    );
    expect(taskRes.newTaskTitle, 'defeat ShadowZero');

    final calcRes = NaviAssistantBrain.respond(
      input: 'calc 16 * 8',
      navi: navi,
      tasks: const [],
      notes: const [],
      zenny: 350,
      wins: 2,
      losses: 0,
      rank: 'C-RANK',
    );
    expect(calcRes.reply.contains('128'), isTrue);

    final focusRes = NaviAssistantBrain.respond(
      input: 'focus 20',
      navi: navi,
      tasks: const [],
      notes: const [],
      zenny: 350,
      wins: 2,
      losses: 0,
      rank: 'C-RANK',
    );
    expect(focusRes.startFocusMinutes, 20);
  });
}
