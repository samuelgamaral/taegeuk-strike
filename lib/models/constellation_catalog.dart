import 'dart:ui';

import '../core/constants.dart';

/// Cardinal sectors of the 1,000-node *Constelação Taegeuk* radial skill tree.
enum ConstellationSector {
  core(
    displayName: 'Dojang Central',
    symbol: '◎',
    primaryColor: GameConstants.imperialGold,
    accentColor: GameConstants.dobokWhite,
    centerOffset: Offset.zero,
  ),
  geon(
    displayName: 'Céu & Trovão',
    symbol: '☰',
    primaryColor: Color(0xFF2D82E0),
    accentColor: Color(0xFF7AE4FF),
    centerOffset: Offset(0, -880),
  ),
  ri(
    displayName: 'Lâmina & Fogo',
    symbol: '☲',
    primaryColor: GameConstants.taegeukCrimson,
    accentColor: Color(0xFFFF8A3D),
    centerOffset: Offset(880, 0),
  ),
  gam(
    displayName: 'Água & Sombra',
    symbol: '☵',
    primaryColor: GameConstants.dancheongJade,
    accentColor: Color(0xFF5BEAD0),
    centerOffset: Offset(0, 880),
  ),
  gon(
    displayName: 'Terra & Ferro',
    symbol: '☷',
    primaryColor: GameConstants.imperialGold,
    accentColor: Color(0xFFC9A46C),
    centerOffset: Offset(-880, 0),
  );

  const ConstellationSector({
    required this.displayName,
    required this.symbol,
    required this.primaryColor,
    required this.accentColor,
    required this.centerOffset,
  });

  final String displayName;
  final String symbol;
  final Color primaryColor;
  final Color accentColor;
  final Offset centerOffset;
}

/// Functional category of each node inside [ConstellationTree].
enum ConstellationNodeKind { root, minor, notable, classUnlock, relic }

/// Playable martial classes: default [aprendiz] plus 8 unlockable tree classes.
enum HeroClassId {
  aprendiz,
  mestreTaegeuk,
  lutadorTrovao,
  laminaHwarang,
  dancarinoVento,
  invocadorKi,
  sombraAdagas,
  mongeBastao,
  guardiaoFerro,
}

/// Equippable relic slots on the hero's layered loadout.
enum GearSlot {
  weapon(displayName: 'Arma'),
  armor(displayName: 'Armadura'),
  headgear(displayName: 'Cabeça'),
  back(displayName: 'Costas'),
  aura(displayName: 'Aura');

  const GearSlot({required this.displayName});

  final String displayName;
}

/// Distinct pixel-art weapon silhouettes drawn by `HeroVisualComposer`.
enum WeaponGeometry {
  bare,
  greaves,
  sword,
  fans,
  orbs,
  daggers,
  staff,
  gauntlets,
  halberd,
}

/// Additive stat modifier payload attached to nodes, classes, and relics.
class StatModifiers {
  const StatModifiers({
    this.bonusMaxHp = 0,
    this.damagePercent = 0.0,
    this.moveSpeedPercent = 0.0,
    this.attackSpeedPercent = 0.0,
    this.meleeRangePercent = 0.0,
    this.meleeArcDegrees = 0.0,
    this.knockbackPercent = 0.0,
    this.critChance = 0.0,
    this.damageReduction = 0.0,
    this.dashCharges = 0,
    this.dashDistancePercent = 0.0,
    this.kiCharges = 0,
    this.kiDamagePercent = 0.0,
    this.cooldownReduction = 0.0,
    this.startingShield = 0,
    this.revives = 0,
    this.furyGainPercent = 0.0,
    this.counterDamagePercent = 0.0,
    this.specialRadiusPercent = 0.0,
    this.specialCooldownReduction = 0.0,
    this.kiCooldownReduction = 0.0,
    this.insigniaBonus = 0.0,
  });

  static const StatModifiers zero = StatModifiers();

  final int bonusMaxHp;
  final double damagePercent;
  final double moveSpeedPercent;
  final double attackSpeedPercent;
  final double meleeRangePercent;
  final double meleeArcDegrees;
  final double knockbackPercent;
  final double critChance;
  final double damageReduction;
  final int dashCharges;
  final double dashDistancePercent;
  final int kiCharges;
  final double kiDamagePercent;
  final double cooldownReduction;
  final int startingShield;
  final int revives;
  final double furyGainPercent;
  final double counterDamagePercent;
  final double specialRadiusPercent;
  final double specialCooldownReduction;
  final double kiCooldownReduction;
  final double insigniaBonus;

  StatModifiers operator +(StatModifiers other) => StatModifiers(
    bonusMaxHp: bonusMaxHp + other.bonusMaxHp,
    damagePercent: damagePercent + other.damagePercent,
    moveSpeedPercent: moveSpeedPercent + other.moveSpeedPercent,
    attackSpeedPercent: attackSpeedPercent + other.attackSpeedPercent,
    meleeRangePercent: meleeRangePercent + other.meleeRangePercent,
    meleeArcDegrees: meleeArcDegrees + other.meleeArcDegrees,
    knockbackPercent: knockbackPercent + other.knockbackPercent,
    critChance: critChance + other.critChance,
    damageReduction: damageReduction + other.damageReduction,
    dashCharges: dashCharges + other.dashCharges,
    dashDistancePercent: dashDistancePercent + other.dashDistancePercent,
    kiCharges: kiCharges + other.kiCharges,
    kiDamagePercent: kiDamagePercent + other.kiDamagePercent,
    cooldownReduction: cooldownReduction + other.cooldownReduction,
    startingShield: startingShield + other.startingShield,
    revives: revives + other.revives,
    furyGainPercent: furyGainPercent + other.furyGainPercent,
    counterDamagePercent: counterDamagePercent + other.counterDamagePercent,
    specialRadiusPercent: specialRadiusPercent + other.specialRadiusPercent,
    specialCooldownReduction:
        specialCooldownReduction + other.specialCooldownReduction,
    kiCooldownReduction: kiCooldownReduction + other.kiCooldownReduction,
    insigniaBonus: insigniaBonus + other.insigniaBonus,
  );
}

/// Static definition of a playable class unlocked in Ring 2 (or default [aprendiz]).
class HeroClassDefinition {
  const HeroClassDefinition({
    required this.id,
    required this.name,
    required this.sector,
    required this.description,
    required this.modifiers,
    required this.baseWeaponName,
    required this.baseWeaponGeometry,
    required this.baseArmorColor,
    required this.accentColor,
  });

  final HeroClassId id;
  final String name;
  final ConstellationSector sector;
  final String description;
  final StatModifiers modifiers;
  final String baseWeaponName;
  final WeaponGeometry baseWeaponGeometry;
  final Color baseArmorColor;
  final Color accentColor;
}

/// Static definition of one of the 52 equippable equipment/appearance relics.
class GearRelicDefinition {
  const GearRelicDefinition({
    required this.id,
    required this.name,
    required this.slot,
    required this.sector,
    required this.ring,
    required this.cost,
    required this.description,
    required this.modifiers,
    required this.primaryColor,
    required this.secondaryColor,
    this.weaponGeometry,
  });

  final String id;
  final String name;
  final GearSlot slot;
  final ConstellationSector sector;
  final int ring;
  final int cost;
  final String description;
  final StatModifiers modifiers;
  final Color primaryColor;
  final Color secondaryColor;
  final WeaponGeometry? weaponGeometry;
}

/// Complete static catalog of all 9 classes and 52 visual/equipment relics.
abstract final class ConstellationCatalog {
  static const List<HeroClassDefinition> classes = [
    HeroClassDefinition(
      id: HeroClassId.aprendiz,
      name: 'Aprendiz do Dojang',
      sector: ConstellationSector.core,
      description: 'Estilo Taekwondo clássico equilibrado do Dojang.',
      modifiers: StatModifiers.zero,
      baseWeaponName: 'Punhos e Pés Nus',
      baseWeaponGeometry: WeaponGeometry.bare,
      baseArmorColor: GameConstants.dobokWhite,
      accentColor: GameConstants.royalBlue,
    ),
    HeroClassDefinition(
      id: HeroClassId.mestreTaegeuk,
      name: 'Mestre Taegeuk',
      sector: ConstellationSector.geon,
      description:
          '+15% cadência de chutes, +25% dano de Contra-Ataque e Chute 3 com +15% alcance.',
      modifiers: StatModifiers(
        attackSpeedPercent: 0.15,
        counterDamagePercent: 0.25,
      ),
      baseWeaponName: 'Grevas Taegeuk Ancestrais',
      baseWeaponGeometry: WeaponGeometry.greaves,
      baseArmorColor: Color(0xFFE8F1FF),
      accentColor: Color(0xFF2D82E0),
    ),
    HeroClassDefinition(
      id: HeroClassId.lutadorTrovao,
      name: 'Lutador do Trovão',
      sector: ConstellationSector.geon,
      description:
          '+15% distância de Dash, +1 carga de Dash e arco elétrico ao acertar o Dash-Kick.',
      modifiers: StatModifiers(
        dashDistancePercent: 0.15,
        dashCharges: 1,
      ),
      baseWeaponName: 'Grevas Relâmpago',
      baseWeaponGeometry: WeaponGeometry.greaves,
      baseArmorColor: Color(0xFFD6EAFF),
      accentColor: Color(0xFF7AE4FF),
    ),
    HeroClassDefinition(
      id: HeroClassId.laminaHwarang,
      name: 'Lâmina Hwarang',
      sector: ConstellationSector.ri,
      description:
          '+28% alcance melee, arco +25°, +18% dano base e -8% cadência.',
      modifiers: StatModifiers(
        meleeRangePercent: 0.28,
        meleeArcDegrees: 25.0,
        damagePercent: 0.18,
        attackSpeedPercent: -0.08,
      ),
      baseWeaponName: 'Espada Hwandudaedo',
      baseWeaponGeometry: WeaponGeometry.sword,
      baseArmorColor: Color(0xFFF6E6E2),
      accentColor: GameConstants.taegeukCrimson,
    ),
    HeroClassDefinition(
      id: HeroClassId.dancarinoVento,
      name: 'Dançarino do Vento',
      sector: ConstellationSector.ri,
      description:
          'Especial +30% raio e -20% recarga; Chute 3 emite rajada frontal extra.',
      modifiers: StatModifiers(
        specialRadiusPercent: 0.30,
        specialCooldownReduction: 0.20,
      ),
      baseWeaponName: 'Leques Buchae Carmesins',
      baseWeaponGeometry: WeaponGeometry.fans,
      baseArmorColor: Color(0xFFFFEFE6),
      accentColor: Color(0xFFFF8A3D),
    ),
    HeroClassDefinition(
      id: HeroClassId.invocadorKi,
      name: 'Invocador de Ki',
      sector: ConstellationSector.gam,
      description:
          '+1 carga de Ki, -20% recarga de Ki, +30% dano de Ki e Kihap perfura +1 alvo.',
      modifiers: StatModifiers(
        kiCharges: 1,
        kiCooldownReduction: 0.20,
        kiDamagePercent: 0.30,
      ),
      baseWeaponName: 'Orbes Espirituais de Jade',
      baseWeaponGeometry: WeaponGeometry.orbs,
      baseArmorColor: Color(0xFFE0F7F2),
      accentColor: Color(0xFF5BEAD0),
    ),
    HeroClassDefinition(
      id: HeroClassId.sombraAdagas,
      name: 'Sombra das Adagas',
      sector: ConstellationSector.gam,
      description:
          '+12% vel. movimento, +18% crítico, Esquiva Perfeita +25%, cadência +20%, alcance -10%.',
      modifiers: StatModifiers(
        moveSpeedPercent: 0.12,
        critChance: 0.18,
        attackSpeedPercent: 0.20,
        meleeRangePercent: -0.10,
      ),
      baseWeaponName: 'Adagas Gêmeas da Lua',
      baseWeaponGeometry: WeaponGeometry.daggers,
      baseArmorColor: Color(0xFF415468),
      accentColor: Color(0xFF5BEAD0),
    ),
    HeroClassDefinition(
      id: HeroClassId.mongeBastao,
      name: 'Monge do Bastão',
      sector: ConstellationSector.gon,
      description:
          '+32% alcance melee, +35% knockback e +25% dano do Especial contra guarda ativa.',
      modifiers: StatModifiers(
        meleeRangePercent: 0.32,
        knockbackPercent: 0.35,
      ),
      baseWeaponName: 'Bastão Bo de Ferro-Bambu',
      baseWeaponGeometry: WeaponGeometry.staff,
      baseArmorColor: Color(0xFFEDE2C7),
      accentColor: GameConstants.imperialGold,
    ),
    HeroClassDefinition(
      id: HeroClassId.guardiaoFerro,
      name: 'Guardião do Ferro',
      sector: ConstellationSector.gon,
      description:
          '+35 Vida Máxima, +15% redução de dano, +20 Escudo inicial e Chute 3 quebra guarda.',
      modifiers: StatModifiers(
        bonusMaxHp: 35,
        damageReduction: 0.15,
        startingShield: 20,
      ),
      baseWeaponName: 'Manoplas de Ferro Joseon',
      baseWeaponGeometry: WeaponGeometry.gauntlets,
      baseArmorColor: Color(0xFF6B655D),
      accentColor: GameConstants.imperialGold,
    ),
  ];

  /// 52 equipment/visual relics: 13 per sector (4 weapons, 4 armors, 3 accessories, 2 auras).
  /// Overall: 16 weapons, 16 armors, 6 headgear, 6 back, 8 auras.
  static const List<GearRelicDefinition> relics = [
    // ================= ☰ NORTE — GEON (4W, 4A, 2H, 1B, 2Au) =================
    GearRelicDefinition(
      id: 'w_geon_grevas_do_relampago',
      name: 'Grevas do Relâmpago',
      slot: GearSlot.weapon,
      sector: ConstellationSector.geon,
      ring: 3,
      cost: 8,
      description: '+8% dano e +5% chance de crítico.',
      modifiers: StatModifiers(damagePercent: 0.08, critChance: 0.05),
      primaryColor: Color(0xFF2D82E0),
      secondaryColor: Color(0xFF7AE4FF),
      weaponGeometry: WeaponGeometry.greaves,
    ),
    GearRelicDefinition(
      id: 'w_geon_manoplas_tempestade',
      name: 'Manoplas da Tempestade',
      slot: GearSlot.weapon,
      sector: ConstellationSector.geon,
      ring: 4,
      cost: 12,
      description: '+11% dano e +8% cadência de chutes.',
      modifiers: StatModifiers(damagePercent: 0.11, attackSpeedPercent: 0.08),
      primaryColor: Color(0xFF4C96FF),
      secondaryColor: Color(0xFFE0F7FF),
      weaponGeometry: WeaponGeometry.gauntlets,
    ),
    GearRelicDefinition(
      id: 'w_geon_grevas_taegeuk_celestes',
      name: 'Grevas Taegeuk Celestes',
      slot: GearSlot.weapon,
      sector: ConstellationSector.geon,
      ring: 5,
      cost: 18,
      description: '+16% dano, +10% crítico e +12% dano de Contra-Ataque.',
      modifiers: StatModifiers(
        damagePercent: 0.16,
        critChance: 0.10,
        counterDamagePercent: 0.12,
      ),
      primaryColor: Color(0xFF0047A0),
      secondaryColor: GameConstants.imperialGold,
      weaponGeometry: WeaponGeometry.greaves,
    ),
    GearRelicDefinition(
      id: 'w_geon_botas_vento_divino',
      name: 'Botas do Vento Divino',
      slot: GearSlot.weapon,
      sector: ConstellationSector.geon,
      ring: 5,
      cost: 20,
      description: '+14% dano, +12% vel. movimento e +10% distância de Dash.',
      modifiers: StatModifiers(
        damagePercent: 0.14,
        moveSpeedPercent: 0.12,
        dashDistancePercent: 0.10,
      ),
      primaryColor: Color(0xFF7AE4FF),
      secondaryColor: GameConstants.dobokWhite,
      weaponGeometry: WeaponGeometry.greaves,
    ),
    GearRelicDefinition(
      id: 'a_geon_dobok_nuvem',
      name: 'Dobok das Nuvens',
      slot: GearSlot.armor,
      sector: ConstellationSector.geon,
      ring: 3,
      cost: 7,
      description: '+14 Vida Máxima e +5% vel. movimento.',
      modifiers: StatModifiers(bonusMaxHp: 14, moveSpeedPercent: 0.05),
      primaryColor: Color(0xFFDBE8FF),
      secondaryColor: Color(0xFF2D82E0),
    ),
    GearRelicDefinition(
      id: 'a_geon_veste_ventania',
      name: 'Veste da Ventania',
      slot: GearSlot.armor,
      sector: ConstellationSector.geon,
      ring: 3,
      cost: 9,
      description: '+12 Vida Máxima, +4% redução de dano e +6% Fúria.',
      modifiers: StatModifiers(
        bonusMaxHp: 12,
        damageReduction: 0.04,
        furyGainPercent: 0.06,
      ),
      primaryColor: Color(0xFF7BA7D7),
      secondaryColor: Color(0xFF7AE4FF),
    ),
    GearRelicDefinition(
      id: 'a_geon_couraca_relampago',
      name: 'Couraça do Relâmpago',
      slot: GearSlot.armor,
      sector: ConstellationSector.geon,
      ring: 5,
      cost: 16,
      description: '+26 Vida Máxima, +7% redução de dano e +8% vel. movimento.',
      modifiers: StatModifiers(
        bonusMaxHp: 26,
        damageReduction: 0.07,
        moveSpeedPercent: 0.08,
      ),
      primaryColor: Color(0xFF234D8E),
      secondaryColor: Color(0xFF7AE4FF),
    ),
    GearRelicDefinition(
      id: 'a_geon_manto_celeste',
      name: 'Armadura do Céu Real',
      slot: GearSlot.armor,
      sector: ConstellationSector.geon,
      ring: 5,
      cost: 19,
      description: '+30 Vida Máxima, +8% redução de dano e +12 Escudo inicial.',
      modifiers: StatModifiers(
        bonusMaxHp: 30,
        damageReduction: 0.08,
        startingShield: 12,
      ),
      primaryColor: Color(0xFF1A3A6E),
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'h_geon_bandana_carmesim',
      name: 'Bandana Carmesim',
      slot: GearSlot.headgear,
      sector: ConstellationSector.geon,
      ring: 3,
      cost: 6,
      description: '+5% vel. movimento.',
      modifiers: StatModifiers(moveSpeedPercent: 0.05),
      primaryColor: GameConstants.taegeukCrimson,
      secondaryColor: Color(0xFFFF7A85),
    ),
    GearRelicDefinition(
      id: 'h_geon_chapeu_gat',
      name: 'Chapéu Gat Joseon',
      slot: GearSlot.headgear,
      sector: ConstellationSector.geon,
      ring: 4,
      cost: 12,
      description: '+5% chance de crítico.',
      modifiers: StatModifiers(critChance: 0.05),
      primaryColor: GameConstants.inkBlack,
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'b_geon_fitas_guerra',
      name: 'Fitas de Guerra Azuis',
      slot: GearSlot.back,
      sector: ConstellationSector.geon,
      ring: 4,
      cost: 13,
      description: '+5% vel. movimento e +4% Fúria.',
      modifiers: StatModifiers(moveSpeedPercent: 0.05, furyGainPercent: 0.04),
      primaryColor: Color(0xFF2D82E0),
      secondaryColor: Color(0xFF7AE4FF),
    ),
    GearRelicDefinition(
      id: 'au_geon_aura_relampago',
      name: 'Aura Relâmpago',
      slot: GearSlot.aura,
      sector: ConstellationSector.geon,
      ring: 3,
      cost: 10,
      description: '+4% chance de crítico.',
      modifiers: StatModifiers(critChance: 0.04),
      primaryColor: Color(0xFF7AE4FF),
      secondaryColor: Color(0xFF2D82E0),
    ),
    GearRelicDefinition(
      id: 'au_geon_rastro_dourado',
      name: 'Rastro Dourado Celeste',
      slot: GearSlot.aura,
      sector: ConstellationSector.geon,
      ring: 5,
      cost: 17,
      description: '+6% ganho de Fúria e +5% Insígnias.',
      modifiers: StatModifiers(furyGainPercent: 0.06, insigniaBonus: 0.05),
      primaryColor: GameConstants.imperialGold,
      secondaryColor: Color(0xFF7AE4FF),
    ),

    // ================= ☲ LESTE — RI (4W, 4A, 1H, 2B, 2Au) =================
    GearRelicDefinition(
      id: 'w_ri_espada_hwandudaedo_aco',
      name: 'Espada Hwandudaedo de Aço',
      slot: GearSlot.weapon,
      sector: ConstellationSector.ri,
      ring: 3,
      cost: 8,
      description: '+10% dano e +12% alcance melee.',
      modifiers: StatModifiers(damagePercent: 0.10, meleeRangePercent: 0.12),
      primaryColor: Color(0xFFDDE3EC),
      secondaryColor: GameConstants.taegeukCrimson,
      weaponGeometry: WeaponGeometry.sword,
    ),
    GearRelicDefinition(
      id: 'w_ri_leques_buchae_fogo',
      name: 'Leques Buchae de Fogo',
      slot: GearSlot.weapon,
      sector: ConstellationSector.ri,
      ring: 4,
      cost: 13,
      description: '+11% dano e +14° arco de ataque.',
      modifiers: StatModifiers(damagePercent: 0.11, meleeArcDegrees: 14.0),
      primaryColor: Color(0xFFFF8A3D),
      secondaryColor: GameConstants.taegeukCrimson,
      weaponGeometry: WeaponGeometry.fans,
    ),
    GearRelicDefinition(
      id: 'w_ri_espada_imperial_dragao',
      name: 'Espada Imperial do Dragão',
      slot: GearSlot.weapon,
      sector: ConstellationSector.ri,
      ring: 5,
      cost: 19,
      description: '+18% dano, +18% alcance melee e +15° arco.',
      modifiers: StatModifiers(
        damagePercent: 0.18,
        meleeRangePercent: 0.18,
        meleeArcDegrees: 15.0,
      ),
      primaryColor: GameConstants.taegeukCrimson,
      secondaryColor: GameConstants.imperialGold,
      weaponGeometry: WeaponGeometry.sword,
    ),
    GearRelicDefinition(
      id: 'w_ri_leques_tufao_dourado',
      name: 'Leques do Tufão Dourado',
      slot: GearSlot.weapon,
      sector: ConstellationSector.ri,
      ring: 5,
      cost: 20,
      description: '+15% dano, +20% raio do Especial e +8% Fúria.',
      modifiers: StatModifiers(
        damagePercent: 0.15,
        specialRadiusPercent: 0.20,
        furyGainPercent: 0.08,
      ),
      primaryColor: GameConstants.imperialGold,
      secondaryColor: Color(0xFFFF8A3D),
      weaponGeometry: WeaponGeometry.fans,
    ),
    GearRelicDefinition(
      id: 'a_ri_dobok_brasa',
      name: 'Dobok da Brasa',
      slot: GearSlot.armor,
      sector: ConstellationSector.ri,
      ring: 3,
      cost: 7,
      description: '+15 Vida Máxima e +5% dano.',
      modifiers: StatModifiers(bonusMaxHp: 15, damagePercent: 0.05),
      primaryColor: Color(0xFFF3DDD8),
      secondaryColor: GameConstants.taegeukCrimson,
    ),
    GearRelicDefinition(
      id: 'a_ri_couraca_silla',
      name: 'Couraça Carmesim Silla',
      slot: GearSlot.armor,
      sector: ConstellationSector.ri,
      ring: 3,
      cost: 9,
      description: '+20 Vida Máxima e +5% redução de dano.',
      modifiers: StatModifiers(bonusMaxHp: 20, damageReduction: 0.05),
      primaryColor: Color(0xFF8F222C),
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'a_ri_armadura_solar',
      name: 'Armadura do Sol Nascente',
      slot: GearSlot.armor,
      sector: ConstellationSector.ri,
      ring: 5,
      cost: 17,
      description: '+28 Vida Máxima, +7% redução de dano e +10% Fúria.',
      modifiers: StatModifiers(
        bonusMaxHp: 28,
        damageReduction: 0.07,
        furyGainPercent: 0.10,
      ),
      primaryColor: Color(0xFFCD2E3A),
      secondaryColor: Color(0xFFFFB240),
    ),
    GearRelicDefinition(
      id: 'a_ri_traje_fenix',
      name: 'Traje da Fênix Escarlate',
      slot: GearSlot.armor,
      sector: ConstellationSector.ri,
      ring: 5,
      cost: 19,
      description: '+32 Vida Máxima, +8% redução de dano e +8% dano.',
      modifiers: StatModifiers(
        bonusMaxHp: 32,
        damageReduction: 0.08,
        damagePercent: 0.08,
      ),
      primaryColor: Color(0xFF5E1620),
      secondaryColor: Color(0xFFFF8A3D),
    ),
    GearRelicDefinition(
      id: 'h_ri_elmo_tigre_baekho',
      name: 'Elmo de Tigre Baekho',
      slot: GearSlot.headgear,
      sector: ConstellationSector.ri,
      ring: 4,
      cost: 13,
      description: '+8 Vida Máxima e +4% crítico.',
      modifiers: StatModifiers(bonusMaxHp: 8, critChance: 0.04),
      primaryColor: GameConstants.dobokWhite,
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'b_ri_capa_imperial',
      name: 'Capa Imperial Carmesim',
      slot: GearSlot.back,
      sector: ConstellationSector.ri,
      ring: 3,
      cost: 8,
      description: '+6% ganho de Fúria.',
      modifiers: StatModifiers(furyGainPercent: 0.06),
      primaryColor: GameConstants.taegeukCrimson,
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'b_ri_manto_chamas',
      name: 'Manto de Chamas',
      slot: GearSlot.back,
      sector: ConstellationSector.ri,
      ring: 5,
      cost: 18,
      description: '+8% ganho de Fúria e +4% redução de dano.',
      modifiers: StatModifiers(furyGainPercent: 0.08, damageReduction: 0.04),
      primaryColor: Color(0xFF8E1A25),
      secondaryColor: Color(0xFFFF8A3D),
    ),
    GearRelicDefinition(
      id: 'au_ri_aura_chamas',
      name: 'Aura de Chamas',
      slot: GearSlot.aura,
      sector: ConstellationSector.ri,
      ring: 3,
      cost: 10,
      description: '+6% ganho de Fúria.',
      modifiers: StatModifiers(furyGainPercent: 0.06),
      primaryColor: Color(0xFFFF8A3D),
      secondaryColor: GameConstants.taegeukCrimson,
    ),
    GearRelicDefinition(
      id: 'au_ri_olhos_carmesins',
      name: 'Olhos Carmesins',
      slot: GearSlot.aura,
      sector: ConstellationSector.ri,
      ring: 4,
      cost: 14,
      description: '+5% chance de crítico.',
      modifiers: StatModifiers(critChance: 0.05),
      primaryColor: Color(0xFFFF4658),
      secondaryColor: GameConstants.imperialGold,
    ),

    // ================= ☵ SUL — GAM (4W, 4A, 2H, 1B, 2Au) =================
    GearRelicDefinition(
      id: 'w_gam_orbes_jade_puro',
      name: 'Orbes de Jade Puro',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gam,
      ring: 3,
      cost: 8,
      description: '+6% dano e +18% dano de Ki.',
      modifiers: StatModifiers(damagePercent: 0.06, kiDamagePercent: 0.18),
      primaryColor: GameConstants.dancheongJade,
      secondaryColor: Color(0xFF5BEAD0),
      weaponGeometry: WeaponGeometry.orbs,
    ),
    GearRelicDefinition(
      id: 'w_gam_adagas_lua_crescente',
      name: 'Adagas da Lua Crescente',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gam,
      ring: 4,
      cost: 13,
      description: '+10% dano, +10% crítico e +6% cadência.',
      modifiers: StatModifiers(
        damagePercent: 0.10,
        critChance: 0.10,
        attackSpeedPercent: 0.06,
      ),
      primaryColor: Color(0xFF8AB4D8),
      secondaryColor: Color(0xFF5BEAD0),
      weaponGeometry: WeaponGeometry.daggers,
    ),
    GearRelicDefinition(
      id: 'w_gam_orbes_eclipse',
      name: 'Orbes do Eclipse',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gam,
      ring: 5,
      cost: 19,
      description: '+12% dano, +30% dano de Ki e -10% recarga de Ki.',
      modifiers: StatModifiers(
        damagePercent: 0.12,
        kiDamagePercent: 0.30,
        kiCooldownReduction: 0.10,
      ),
      primaryColor: Color(0xFF1F2B47),
      secondaryColor: Color(0xFF5BEAD0),
      weaponGeometry: WeaponGeometry.orbs,
    ),
    GearRelicDefinition(
      id: 'w_gam_adagas_sombrias_jade',
      name: 'Adagas Sombrias de Jade',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gam,
      ring: 5,
      cost: 20,
      description: '+15% dano, +15% crítico e +8% vel. movimento.',
      modifiers: StatModifiers(
        damagePercent: 0.15,
        critChance: 0.15,
        moveSpeedPercent: 0.08,
      ),
      primaryColor: Color(0xFF103E35),
      secondaryColor: Color(0xFF4BE0B8),
      weaponGeometry: WeaponGeometry.daggers,
    ),
    GearRelicDefinition(
      id: 'a_gam_dobok_mare',
      name: 'Dobok da Maré',
      slot: GearSlot.armor,
      sector: ConstellationSector.gam,
      ring: 3,
      cost: 7,
      description: '+14 Vida Máxima e +5% redução de recarga.',
      modifiers: StatModifiers(bonusMaxHp: 14, cooldownReduction: 0.05),
      primaryColor: Color(0xFFD6F2EC),
      secondaryColor: GameConstants.dancheongJade,
    ),
    GearRelicDefinition(
      id: 'a_gam_traje_bambu_sombrio',
      name: 'Traje Bambu Sombrio',
      slot: GearSlot.armor,
      sector: ConstellationSector.gam,
      ring: 3,
      cost: 9,
      description: '+16 Vida Máxima, +4% redução de dano e +6% vel. movimento.',
      modifiers: StatModifiers(
        bonusMaxHp: 16,
        damageReduction: 0.04,
        moveSpeedPercent: 0.06,
      ),
      primaryColor: Color(0xFF284846),
      secondaryColor: Color(0xFF5BEAD0),
    ),
    GearRelicDefinition(
      id: 'a_gam_manto_nevoa_azul',
      name: 'Manto da Névoa Serena',
      slot: GearSlot.armor,
      sector: ConstellationSector.gam,
      ring: 5,
      cost: 16,
      description: '+24 Vida Máxima, +6% redução de dano e +10% recarga geral.',
      modifiers: StatModifiers(
        bonusMaxHp: 24,
        damageReduction: 0.06,
        cooldownReduction: 0.10,
      ),
      primaryColor: Color(0xFF164A52),
      secondaryColor: Color(0xFF5BEAD0),
    ),
    GearRelicDefinition(
      id: 'a_gam_armadura_lotus',
      name: 'Armadura do Lótus Glacial',
      slot: GearSlot.armor,
      sector: ConstellationSector.gam,
      ring: 5,
      cost: 19,
      description: '+30 Vida Máxima, +7% redução de dano e +15 Escudo inicial.',
      modifiers: StatModifiers(
        bonusMaxHp: 30,
        damageReduction: 0.07,
        startingShield: 15,
      ),
      primaryColor: Color(0xFF0E6E61),
      secondaryColor: Color(0xFFC8FFF4),
    ),
    GearRelicDefinition(
      id: 'h_gam_coroa_imperial_silla',
      name: 'Coroa Imperial Silla',
      slot: GearSlot.headgear,
      sector: ConstellationSector.gam,
      ring: 4,
      cost: 13,
      description: '+5% Insígnias ganhas.',
      modifiers: StatModifiers(insigniaBonus: 0.05),
      primaryColor: GameConstants.imperialGold,
      secondaryColor: Color(0xFF5BEAD0),
    ),
    GearRelicDefinition(
      id: 'h_gam_mascara_sombria',
      name: 'Máscara Sombria',
      slot: GearSlot.headgear,
      sector: ConstellationSector.gam,
      ring: 3,
      cost: 8,
      description: '+5% chance de crítico.',
      modifiers: StatModifiers(critChance: 0.05),
      primaryColor: Color(0xFF1C2333),
      secondaryColor: Color(0xFF5BEAD0),
    ),
    GearRelicDefinition(
      id: 'b_gam_asas_vento',
      name: 'Asas de Vento',
      slot: GearSlot.back,
      sector: ConstellationSector.gam,
      ring: 5,
      cost: 18,
      description: '+6% vel. movimento e +4% redução de recarga.',
      modifiers: StatModifiers(moveSpeedPercent: 0.06, cooldownReduction: 0.04),
      primaryColor: Color(0xFFA7F7EA),
      secondaryColor: Color(0xFF1E8A6E),
    ),
    GearRelicDefinition(
      id: 'au_gam_nevoa_jade',
      name: 'Névoa de Jade',
      slot: GearSlot.aura,
      sector: ConstellationSector.gam,
      ring: 3,
      cost: 10,
      description: '+5 Escudo inicial.',
      modifiers: StatModifiers(startingShield: 5),
      primaryColor: GameConstants.dancheongJade,
      secondaryColor: Color(0xFF5BEAD0),
    ),
    GearRelicDefinition(
      id: 'au_gam_rastro_sombrio',
      name: 'Rastro Sombrio',
      slot: GearSlot.aura,
      sector: ConstellationSector.gam,
      ring: 4,
      cost: 15,
      description: '+4% crítico e +5% Insígnias.',
      modifiers: StatModifiers(critChance: 0.04, insigniaBonus: 0.05),
      primaryColor: Color(0xFF283A52),
      secondaryColor: Color(0xFF5BEAD0),
    ),

    // ================= ☷ OESTE — GON (4W, 4A, 1H, 2B, 2Au) =================
    GearRelicDefinition(
      id: 'w_gon_bastao_bambu_sagrado',
      name: 'Bastão Bo de Bambu Sagrado',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gon,
      ring: 3,
      cost: 8,
      description: '+9% dano, +14% alcance melee e +15% knockback.',
      modifiers: StatModifiers(
        damagePercent: 0.09,
        meleeRangePercent: 0.14,
        knockbackPercent: 0.15,
      ),
      primaryColor: Color(0xFF8AA856),
      secondaryColor: GameConstants.imperialGold,
      weaponGeometry: WeaponGeometry.staff,
    ),
    GearRelicDefinition(
      id: 'w_gon_manoplas_ferro_forjado',
      name: 'Manoplas de Ferro Forjado',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gon,
      ring: 4,
      cost: 13,
      description: '+12% dano, +20% knockback e +10 Vida Máxima.',
      modifiers: StatModifiers(
        damagePercent: 0.12,
        knockbackPercent: 0.20,
        bonusMaxHp: 10,
      ),
      primaryColor: Color(0xFF6B655D),
      secondaryColor: Color(0xFFC9A46C),
      weaponGeometry: WeaponGeometry.gauntlets,
    ),
    GearRelicDefinition(
      id: 'w_gon_bastao_do_ceu',
      name: 'Bastão do Céu',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gon,
      ring: 5,
      cost: 18,
      description: '+16% dano, +25% alcance melee e +22% knockback.',
      modifiers: StatModifiers(
        damagePercent: 0.16,
        meleeRangePercent: 0.25,
        knockbackPercent: 0.22,
      ),
      primaryColor: GameConstants.imperialGold,
      secondaryColor: GameConstants.dobokWhite,
      weaponGeometry: WeaponGeometry.staff,
    ),
    GearRelicDefinition(
      id: 'w_gon_alabarda_tigre_branco',
      name: 'Alabarda do Tigre Branco',
      slot: GearSlot.weapon,
      sector: ConstellationSector.gon,
      ring: 5,
      cost: 20,
      description: '+18% dano, +20% alcance melee e +12° arco.',
      modifiers: StatModifiers(
        damagePercent: 0.18,
        meleeRangePercent: 0.20,
        meleeArcDegrees: 12.0,
      ),
      primaryColor: Color(0xFFE7EDF5),
      secondaryColor: GameConstants.imperialGold,
      weaponGeometry: WeaponGeometry.halberd,
    ),
    GearRelicDefinition(
      id: 'a_gon_dobok_granito',
      name: 'Dobok de Granito',
      slot: GearSlot.armor,
      sector: ConstellationSector.gon,
      ring: 3,
      cost: 7,
      description: '+22 Vida Máxima e +5% redução de dano.',
      modifiers: StatModifiers(bonusMaxHp: 22, damageReduction: 0.05),
      primaryColor: Color(0xFFC9BFA9),
      secondaryColor: Color(0xFF6B655D),
    ),
    GearRelicDefinition(
      id: 'a_gon_couraca_ferro_jade',
      name: 'Couraça de Ferro e Jade',
      slot: GearSlot.armor,
      sector: ConstellationSector.gon,
      ring: 3,
      cost: 9,
      description: '+24 Vida Máxima, +6% redução de dano e +10 Escudo inicial.',
      modifiers: StatModifiers(
        bonusMaxHp: 24,
        damageReduction: 0.06,
        startingShield: 10,
      ),
      primaryColor: Color(0xFF535E5B),
      secondaryColor: GameConstants.dancheongJade,
    ),
    GearRelicDefinition(
      id: 'a_gon_armadura_montanha',
      name: 'Armadura da Montanha',
      slot: GearSlot.armor,
      sector: ConstellationSector.gon,
      ring: 5,
      cost: 17,
      description: '+36 Vida Máxima, +10% redução de dano e +18 Escudo inicial.',
      modifiers: StatModifiers(
        bonusMaxHp: 36,
        damageReduction: 0.10,
        startingShield: 18,
      ),
      primaryColor: Color(0xFF7B633A),
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'a_gon_couraca_baekho',
      name: 'Couraça Suprema Baekho',
      slot: GearSlot.armor,
      sector: ConstellationSector.gon,
      ring: 5,
      cost: 20,
      description: '+40 Vida Máxima, +12% redução de dano e +25 Escudo inicial.',
      modifiers: StatModifiers(
        bonusMaxHp: 40,
        damageReduction: 0.12,
        startingShield: 25,
      ),
      primaryColor: Color(0xFFECE6D8),
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'h_gon_diadema_jade',
      name: 'Diadema de Jade',
      slot: GearSlot.headgear,
      sector: ConstellationSector.gon,
      ring: 3,
      cost: 8,
      description: '+10 Vida Máxima e +5 Escudo inicial.',
      modifiers: StatModifiers(bonusMaxHp: 10, startingShield: 5),
      primaryColor: GameConstants.dancheongJade,
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'b_gon_anel_trigramas',
      name: 'Anel de Trigramas',
      slot: GearSlot.back,
      sector: ConstellationSector.gon,
      ring: 4,
      cost: 14,
      description: '+5% redução de dano e +5% Fúria.',
      modifiers: StatModifiers(damageReduction: 0.05, furyGainPercent: 0.05),
      primaryColor: GameConstants.imperialGold,
      secondaryColor: GameConstants.royalBlue,
    ),
    GearRelicDefinition(
      id: 'b_gon_estandarte_dojang',
      name: 'Estandarte do Dojang',
      slot: GearSlot.back,
      sector: ConstellationSector.gon,
      ring: 5,
      cost: 18,
      description: '+4% redução de dano e +5% Insígnias.',
      modifiers: StatModifiers(damageReduction: 0.04, insigniaBonus: 0.05),
      primaryColor: GameConstants.royalBlue,
      secondaryColor: GameConstants.taegeukCrimson,
    ),
    GearRelicDefinition(
      id: 'au_gon_pedras_orbitantes',
      name: 'Pedras Orbitantes',
      slot: GearSlot.aura,
      sector: ConstellationSector.gon,
      ring: 4,
      cost: 14,
      description: '+6 Escudo inicial e +5% Insígnias.',
      modifiers: StatModifiers(startingShield: 6, insigniaBonus: 0.05),
      primaryColor: Color(0xFFC9A46C),
      secondaryColor: GameConstants.imperialGold,
    ),
    GearRelicDefinition(
      id: 'au_gon_aura_taegeuk_suprema',
      name: 'Aura Taegeuk Suprema',
      slot: GearSlot.aura,
      sector: ConstellationSector.gon,
      ring: 5,
      cost: 20,
      description: '+6% Fúria, +4% crítico e +5 Escudo inicial.',
      modifiers: StatModifiers(
        furyGainPercent: 0.06,
        critChance: 0.04,
        startingShield: 5,
      ),
      primaryColor: GameConstants.taegeukCrimson,
      secondaryColor: GameConstants.royalBlue,
    ),
  ];

  static final Map<HeroClassId, HeroClassDefinition> _classMap = {
    for (final c in classes) c.id: c,
  };

  static final Map<String, GearRelicDefinition> _relicMap = {
    for (final r in relics) r.id: r,
  };

  static HeroClassDefinition classById(HeroClassId id) => _classMap[id]!;

  static GearRelicDefinition? relicById(String? id) =>
      id == null ? null : _relicMap[id];

  static List<GearRelicDefinition> relicsForSector(ConstellationSector sector) =>
      relics.where((r) => r.sector == sector).toList(growable: false);
}
