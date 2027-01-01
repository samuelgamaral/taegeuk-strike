import 'dart:ui';

/// Shared palette, camera/arena dimensions, and movement/combat constants for
/// Taegeuk Strike.
abstract final class GameConstants {
  // Traditional Korean Taegeuk & Obangsaek palette.
  static const Color dobokWhite = Color(0xFFF7F5EE);
  static const Color taegeukCrimson = Color(0xFFCD2E3A);
  static const Color royalBlue = Color(0xFF0047A0);
  static const Color inkBlack = Color(0xFF141824);
  static const Color imperialGold = Color(0xFFF2B705);
  static const Color dancheongJade = Color(0xFF1E8A6E);

  // Translucent lacquer surface used by HUD and modal overlays.
  static const Color uiLacquer = Color(0xE6141824);

  // Camera & arena geometry bounds (full-bleed up to 21:9 ultrawide).
  static const double logicalHeight = 270.0;
  static const double minArenaWidth = 680.0;
  static const double minArenaHeight = 420.0;
  static const double maxDt = 0.05;

  // Touch & movement feel constants (§5.3).
  static const double joystickMaxRadiusDp = 52.0;
  static const double joystickDeadzone = 0.12;
  static const double playerMoveSpeed = 165.0;
  static const double playerAccelTime = 0.045;
  static const double playerDecelTime = 0.055;

  // Dash / Naaga constants (§5.3).
  static const double dashDistance = 76.0;
  static const double dashDuration = 0.15;
  static const double dashIFrameGrace = 0.04;
  static const double dashRechargeTime = 0.55;
  static const double dashKickWindow = 0.12;
  static const double dashKickDamageScale = 1.25;
  static const int dashGhostCount = 4;

  // Buffering, Perfect Dodge (Pihagi) & Soft Aim Assist (§5.3).
  static const double inputBufferDuration = 0.14;
  static const double perfectDodgeSlowMoDuration = 0.08;
  static const double perfectDodgeTimeScale = 0.25;
  static const double perfectDodgeFuryGain = 20.0;
  static const double counterWindowDuration = 1.2;
  static const double counterDamageBonus = 0.50;
  static const double softAimRange = 110.0;
  static const double softAimHalfAngleDegrees = 35.0;

  // Combat kit timings, multipliers & impact juice (§5.3 & §5.4).
  static const double specialCooldown = 2.2;
  static const int kiBaseCharges = 2;
  static const double kiRechargeTime = 2.8;
  static const double kiMarkDamageBonus = 0.25;
  static const double kiMarkDuration = 4.0;
  static const int wallSlamBaseBonus = 15;
  static const double critMultiplier = 1.5;
  static const double hitstopLight = 0.030;
  static const double hitstopHeavy = 0.055;
  static const double hitstopKillOrBoss = 0.075;

  // Player base stats & v2 Constellation hard caps (§7.2).
  static const int baseMaxHp = 100;
  static const int baseDashCharges = 1;
  static const int maxBaseDashChargesCap = 3;
  static const int maxDashChargesCap = 4; // includes Vento Celeste
  static const int maxKiChargesCap = 5;
  static const int maxRevivesCap = 3;
  static const double maxMoveSpeedMultiplier = 1.60;
  static const double maxAttackCadenceMultiplier = 1.45;
  static const double maxDamageReduction = 0.60;
  static const double maxCritChance = 0.75;
  static const double maxCooldownReduction = 0.45;
  static const double maxMeleeRangeMultiplier = 1.60;
  static const int startingShieldCap = 60;
  static const int maxTotalShieldCap = 80;
  static const double reviveHpFraction = 0.40;

  // Run & Boon pool rules (§5.5).
  static const int totalRooms = 9;
  static const int goldFallbackWon = 60;
  static const int maxBoonLevel = 5;
  static const int boonOfferCount = 3;
}
