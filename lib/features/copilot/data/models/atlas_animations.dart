// ============================================================================
// atlas_animations.dart
// Purpose: Defines procedural animation keyframes, facial expressions,
//          particle bursts, and prompt-matching helpers for the Atlas mascot.
// Role in app: Data/model layer for the copilot feature; supplies the 56
//              built-in acts (`kAtlasAnimations`), legacy action mapping, and
//              keyword-based act selection used by copilot UI and chat views.
// ============================================================================

import 'dart:math' as math;

/// Facial expression displayed on Atlas's visor during an animation or reaction.
enum AtlasExpression {
  /// Default neutral visor face.
  normal,
  /// Cheerful curved-eye smile.
  happy,
  /// Wide open laughing expression.
  laugh,
  /// Playful single-eye wink.
  wink,
  /// Heart-shaped eyes for affection.
  heart,
  /// Warm loving expression.
  love,
  /// Sparkling star-struck eyes.
  star,
  /// Half-closed drowsy eyes.
  sleepy,
  /// Spiraling/dazed visor eyes.
  dizzy,
  /// Furrowed grumpy expression.
  angry,
  /// Teary crying visor face.
  cry,
  /// Droopy downcast expression.
  sad,
  /// Digital Matrix-style scanning visor.
  matrix,
  /// Confident sunglasses/cool expression.
  cool,
  /// Pensive looking/thinking expression.
  thinking,
  /// Shocked/overwhelmed mind-blown face.
  mindblown,
  /// Wide-eyed surprise.
  surprised,
  /// Blushing bashful expression.
  shy,
  /// Playful `:3` cat mouth/eyes expression.
  cat,
  /// Confident side-smile smirk.
  smirk,
}

/// Particle burst style emitted around Atlas when an act plays.
enum AtlasParticleBurstType {
  /// Twinkling star particles.
  stars,
  /// Floating heart particles.
  hearts,
  /// Celebratory multicolor confetti bits.
  confetti,
  /// Floating musical notes.
  music,
  /// Rising sleep `Z` symbols.
  zzz,
  /// Digital/cybernetic glyphs and sparks.
  cyber,
  /// Electric lightning sparks.
  lightning,
  /// Falling raindrop particles.
  rain,
  /// Puffing steam clouds.
  steam,
  /// Expanding radial shockwave ring.
  shockwave,
}

/// Filter category labels (starting with `'All'`) shown in the Atlas animation picker.
const List<String> kAtlasAnimationCategories = [
  'All',
  'Greetings & Affection',
  'Thinking, Coding & Work',
  'Joy, Celebration & Dance',
  'Playful, Funny & Quirky',
  'Emotions & Reactions',
  'Cosmic & Magic Acts',
];

/// Immutable pose snapshot for a single frame of an Atlas procedural animation.
///
/// Default values represent Atlas's neutral resting pose; each animation's
/// `evaluate` callback overrides only the channels it animates.
class AtlasKinematicFrame {
  /// Creates a frame pose with optional overrides relative to the neutral pose.
  const AtlasKinematicFrame({
    this.x = 0.0,
    this.y = 0.0,
    this.rotZ = 0.0,
    this.spinY = 0.0,
    this.sx = 1.0,
    this.sy = 1.0,
    this.ear = 0.0,
    this.handLX = 0.0,
    this.handLY = 0.0,
    this.handLRot = 0.25,
    this.handRX = 0.0,
    this.handRY = 0.0,
    this.handRRot = -0.25,
    this.ringSpd = 1.0,
    this.ringScale = 1.0,
    this.starScale = 1.0,
    this.visorGlow = 1.0,
  });

  /// Horizontal body offset relative to center (positive moves right).
  final double x;

  /// Vertical body offset relative to center (positive moves up).
  final double y;

  /// 2D roll/tilt angle in radians around the Z-axis.
  final double rotZ;

  /// 3D yaw/spin angle in radians around the vertical Y-axis.
  final double spinY;

  /// Horizontal body scale multiplier (`1.0` = neutral width; used for squash/stretch).
  final double sx;

  /// Vertical body scale multiplier (`1.0` = neutral height; used for squash/stretch).
  final double sy;

  /// Ear perk/droop offset (`0.0` = neutral, positive perks up, negative droops).
  final double ear;

  /// Left hand horizontal offset from its resting anchor.
  final double handLX;

  /// Left hand vertical offset from its resting anchor.
  final double handLY;

  /// Left hand rotation angle in radians (defaults to `0.25`).
  final double handLRot;

  /// Right hand horizontal offset from its resting anchor.
  final double handRX;

  /// Right hand vertical offset from its resting anchor.
  final double handRY;

  /// Right hand rotation angle in radians (defaults to `-0.25`).
  final double handRRot;

  /// Multiplier for orbital ring rotation speed (`1.0` = baseline speed).
  final double ringSpd;

  /// Scale multiplier for the orbital ring radius (`1.0` = normal size).
  final double ringScale;

  /// Scale multiplier for Atlas's accent star (`1.0` = normal size).
  final double starScale;

  /// Glow brightness multiplier for the visor (`1.0` = normal brightness).
  final double visorGlow;
}

/// Complete blueprint for one procedural Atlas mascot animation ("act").
class AtlasAnimationDef {
  /// Creates an animation definition with metadata and a procedural frame evaluator.
  const AtlasAnimationDef({
    required this.id,
    required this.name,
    required this.category,
    required this.icon,
    required this.durationSec,
    required this.expr,
    required this.particle,
    required this.evaluate,
  });

  /// Stable snake_case identifier used for persistence, lookup, and legacy mapping.
  final String id;

  /// Human-readable label displayed in the animation picker UI.
  final String name;

  /// Category title matching an entry in `kAtlasAnimationCategories`.
  final String category;

  /// Emoji badge shown next to the animation name.
  final String icon;

  /// Playback duration of one animation cycle in seconds.
  final double durationSec;

  /// Facial expression shown on the visor while this act plays.
  final AtlasExpression expr;

  /// Particle burst effect spawned when this act triggers.
  final AtlasParticleBurstType particle;

  /// Pure frame generator taking `elapsed` seconds and normalized progress (`0.0` to `1.0`).
  final AtlasKinematicFrame Function(double elapsed, double p) evaluate;
}

/// Smooth half-sine bell curve (`0 -> 1 -> 0`) over normalized progress `p` (`0.0` to `1.0`).
///
/// Peaks at `1.0` when `p == 0.5` so motions lift and return cleanly to rest.
double _bell(double p) => math.sin(p * math.pi);

/// Built-in catalog of 56 procedural Atlas animations across 6 themed categories.
///
/// Inside each `evaluate(t, p)` callback: `t` is total elapsed seconds (ideal for
/// continuous oscillations), and `p` is normalized progress from `0.0` to `1.0`.
final List<AtlasAnimationDef> kAtlasAnimations = [
  // 1. Greetings & Affection (10)
  AtlasAnimationDef(
    id: 'wave_bounce',
    name: 'Wave & Bounce',
    category: 'Greetings & Affection',
    icon: '👋',
    durationSec: 2.2,
    expr: AtlasExpression.happy,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: math.sin(p * math.pi * 2).abs() * 0.18,
      rotZ: math.sin(p * math.pi * 4) * 0.14,
      handRY: 0.45 + math.sin(t * 14) * 0.18,
      handRX: 0.12,
      handRRot: math.sin(t * 14) * 0.5,
      ear: math.sin(t * 12) * 0.18,
    ),
  ),
  AtlasAnimationDef(
    id: 'polite_bow',
    name: 'Polite Bow',
    category: 'Greetings & Affection',
    icon: '🙇',
    durationSec: 2.0,
    expr: AtlasExpression.wink,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * -0.1,
      rotZ: _bell(p) * 0.12,
      handLY: -_bell(p) * 0.15,
      handRY: -_bell(p) * 0.15,
    ),
  ),
  AtlasAnimationDef(
    id: 'blow_kiss',
    name: 'Blow a Kiss',
    category: 'Greetings & Affection',
    icon: '😘',
    durationSec: 2.2,
    expr: AtlasExpression.wink,
    particle: AtlasParticleBurstType.hearts,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.12,
      rotZ: _bell(p) * -0.12,
      handRY: _bell(p) * 0.35,
      handRX: _bell(p) * -0.35,
      handRRot: 0.8,
      visorGlow: 1.35,
    ),
  ),
  AtlasAnimationDef(
    id: 'shy_blush_hide',
    name: 'Shy Blush',
    category: 'Greetings & Affection',
    icon: '😳',
    durationSec: 2.4,
    expr: AtlasExpression.shy,
    particle: AtlasParticleBurstType.hearts,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * -0.14,
      sx: 0.92,
      sy: 0.94,
      rotZ: math.sin(p * math.pi * 4) * 0.08,
      handLX: 0.45,
      handLY: 0.15,
      handRX: -0.45,
      handRY: 0.15,
    ),
  ),
  AtlasAnimationDef(
    id: 'happy_spin',
    name: 'Happy Spin',
    category: 'Greetings & Affection',
    icon: '🌪️',
    durationSec: 1.8,
    expr: AtlasExpression.happy,
    particle: AtlasParticleBurstType.confetti,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.35,
      spinY: p * math.pi * 2,
      ear: 0.25,
      ringSpd: 3.5,
      starScale: 1.6,
    ),
  ),
  AtlasAnimationDef(
    id: 'warm_hug_lean',
    name: 'Warm Hug',
    category: 'Greetings & Affection',
    icon: '🤗',
    durationSec: 2.3,
    expr: AtlasExpression.love,
    particle: AtlasParticleBurstType.hearts,
    evaluate: (t, p) => AtlasKinematicFrame(
      sx: 1.0 + _bell(p) * 0.08,
      sy: 1.0 + _bell(p) * 0.08,
      handLX: _bell(p) * 0.3,
      handLY: _bell(p) * 0.2,
      handLRot: 1.0,
      handRX: -_bell(p) * 0.3,
      handRY: _bell(p) * 0.2,
      handRRot: -1.0,
    ),
  ),
  AtlasAnimationDef(
    id: 'excited_hop',
    name: 'Excited Hop',
    category: 'Greetings & Affection',
    icon: '🐇',
    durationSec: 2.0,
    expr: AtlasExpression.laugh,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) {
      // Split the timeline into 3 back-to-back hop cycles with squash & stretch.
      final b = (p * 3) % 1.0;
      return AtlasKinematicFrame(
        y: _bell(b) * 0.44,
        sx: 1.0 + (1.0 - _bell(b)) * 0.1,
        sy: 1.0 + _bell(b) * 0.14,
        ear: _bell(b) * 0.3,
      );
    },
  ),
  AtlasAnimationDef(
    id: 'wink_sparkle',
    name: 'Wink & Sparkle',
    category: 'Greetings & Affection',
    icon: '😉',
    durationSec: 1.8,
    expr: AtlasExpression.wink,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      rotZ: _bell(p) * -0.18,
      handRY: _bell(p) * 0.2,
      starScale: 2.0,
      visorGlow: 1.5,
    ),
  ),
  AtlasAnimationDef(
    id: 'cheer_bounce',
    name: 'Cheer Squad',
    category: 'Greetings & Affection',
    icon: '🙌',
    durationSec: 2.2,
    expr: AtlasExpression.laugh,
    particle: AtlasParticleBurstType.confetti,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: math.sin(p * math.pi * 4).abs() * 0.25,
      handLY: 0.45 + math.sin(t * 16) * 0.18,
      handRY: 0.45 + math.sin(t * 16) * 0.18,
      handLRot: 2.4,
      handRRot: -2.4,
    ),
  ),
  AtlasAnimationDef(
    id: 'heartbeat_float',
    name: 'Heartbeat Float',
    category: 'Greetings & Affection',
    icon: '💓',
    durationSec: 2.4,
    expr: AtlasExpression.heart,
    particle: AtlasParticleBurstType.hearts,
    evaluate: (t, p) {
      // Six rectified sine pulses create rhythmic heartbeat scale and visor flashes.
      final beat = math.sin(p * math.pi * 6).abs() * 0.14;
      return AtlasKinematicFrame(
        y: _bell(p) * 0.15,
        sx: 1.0 + beat,
        sy: 1.0 + beat,
        visorGlow: 1.2 + beat * 3,
      );
    },
  ),

  // 2. Thinking, Coding & Work (10)
  AtlasAnimationDef(
    id: 'deep_thinker',
    name: 'Deep Thinker',
    category: 'Thinking, Coding & Work',
    icon: '🤔',
    durationSec: 2.6,
    expr: AtlasExpression.thinking,
    particle: AtlasParticleBurstType.lightning,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.08,
      rotZ: _bell(p) * -0.22,
      handRX: -0.45,
      handRY: -0.05,
      handRRot: -0.9,
      ringSpd: 0.35,
    ),
  ),
  AtlasAnimationDef(
    id: 'brainstorm_eureka',
    name: 'Eureka! Idea',
    category: 'Thinking, Coding & Work',
    icon: '💡',
    durationSec: 2.2,
    expr: AtlasExpression.star,
    particle: AtlasParticleBurstType.lightning,
    // Pause calmly until p = 0.35, then spring up and raise a hand on the "aha!" beat.
    evaluate: (t, p) => AtlasKinematicFrame(
      y: p > 0.35 ? math.sin((p - 0.35) * math.pi * 1.5) * 0.42 : 0.0,
      starScale: p > 0.35 ? 2.2 : 1.0,
      visorGlow: 1.65,
      handRY: p > 0.35 ? 0.55 : 0.0,
      handRRot: -2.2,
    ),
  ),
  AtlasAnimationDef(
    id: 'speed_typing',
    name: 'Speed Coding',
    category: 'Thinking, Coding & Work',
    icon: '⌨️',
    durationSec: 2.3,
    expr: AtlasExpression.matrix,
    particle: AtlasParticleBurstType.cyber,
    // Out-of-phase high-frequency sine/cosine drives rapid alternating hand taps.
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * -0.06,
      handLY: math.sin(t * 26) * 0.16,
      handRY: math.cos(t * 26) * 0.16,
      handLRot: 1.1,
      handRRot: -1.1,
      visorGlow: 1.45,
    ),
  ),
  AtlasAnimationDef(
    id: 'cyber_laser_scan',
    name: 'Laser Scan',
    category: 'Thinking, Coding & Work',
    icon: '📡',
    durationSec: 2.5,
    expr: AtlasExpression.matrix,
    particle: AtlasParticleBurstType.cyber,
    evaluate: (t, p) => AtlasKinematicFrame(
      spinY: math.sin(p * math.pi * 2) * 0.8,
      ringSpd: 3.5,
      visorGlow: 1.75,
    ),
  ),
  AtlasAnimationDef(
    id: 'scholarly_read',
    name: 'Scholarly Study',
    category: 'Thinking, Coding & Work',
    icon: '📖',
    durationSec: 2.5,
    expr: AtlasExpression.normal,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.06,
      rotZ: math.sin(p * math.pi * 4) * 0.05,
      handLY: -0.05,
      handRY: -0.05,
      handLX: 0.25,
      handRX: -0.25,
    ),
  ),
  AtlasAnimationDef(
    id: 'matrix_calculate',
    name: 'Matrix Crunching',
    category: 'Thinking, Coding & Work',
    icon: '🧮',
    durationSec: 2.4,
    expr: AtlasExpression.matrix,
    particle: AtlasParticleBurstType.cyber,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.25,
      ringSpd: 5.5,
      ringScale: 1.15,
      visorGlow: 1.7,
    ),
  ),
  AtlasAnimationDef(
    id: 'debug_squint',
    name: 'Debugging Squint',
    category: 'Thinking, Coding & Work',
    icon: '🧐',
    durationSec: 2.3,
    expr: AtlasExpression.thinking,
    particle: AtlasParticleBurstType.cyber,
    evaluate: (t, p) => AtlasKinematicFrame(
      rotZ: _bell(p) * -0.18,
      sx: 1.0 + _bell(p) * 0.06,
      sy: 1.0 - _bell(p) * 0.04,
      ringSpd: 0.25,
    ),
  ),
  AtlasAnimationDef(
    id: 'idea_spark_burst',
    name: 'Idea Sparkle',
    category: 'Thinking, Coding & Work',
    icon: '✨',
    durationSec: 2.0,
    expr: AtlasExpression.surprised,
    particle: AtlasParticleBurstType.lightning,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.26,
      sx: 1.0 + _bell(p) * 0.1,
      sy: 1.0 + _bell(p) * 0.1,
      starScale: 2.3,
      visorGlow: 1.75,
    ),
  ),
  AtlasAnimationDef(
    id: 'hyper_loading_orbit',
    name: 'Hyper Orbit Load',
    category: 'Thinking, Coding & Work',
    icon: '⚙️',
    durationSec: 2.4,
    expr: AtlasExpression.dizzy,
    particle: AtlasParticleBurstType.cyber,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.22,
      ringSpd: 7.0,
      spinY: p * math.pi * 2,
      visorGlow: 1.5,
    ),
  ),
  AtlasAnimationDef(
    id: 'zen_focus_levitate',
    name: 'Zen Flow Mode',
    category: 'Thinking, Coding & Work',
    icon: '🧘',
    durationSec: 3.0,
    expr: AtlasExpression.happy,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.42,
      ringSpd: 0.5,
      ringScale: 1.15,
      handLY: -0.05,
      handRY: -0.05,
      handLX: 0.3,
      handRX: -0.3,
    ),
  ),

  // 3. Joy, Celebration & Dance (10)
  AtlasAnimationDef(
    id: 'victory_backflip',
    name: 'Victory Flip',
    category: 'Joy, Celebration & Dance',
    icon: '🤸',
    durationSec: 1.8,
    expr: AtlasExpression.laugh,
    particle: AtlasParticleBurstType.confetti,
    // Full 360-degree backward roll synchronized with a high parabolic jump arc.
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.65,
      rotZ: -p * math.pi * 2,
      sx: 0.94,
      sy: 1.06,
      visorGlow: 1.5,
    ),
  ),
  AtlasAnimationDef(
    id: 'disco_groove',
    name: 'Disco Groove',
    category: 'Joy, Celebration & Dance',
    icon: '🪩',
    durationSec: 2.8,
    expr: AtlasExpression.cool,
    particle: AtlasParticleBurstType.music,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.sin(p * math.pi * 4) * 0.3,
      y: math.sin(p * math.pi * 8).abs() * 0.16,
      rotZ: math.sin(p * math.pi * 4) * 0.16,
      handLY: math.sin(p * math.pi * 4) * 0.35,
      handRY: -math.sin(p * math.pi * 4) * 0.35,
      handLRot: 2.1,
      handRRot: -2.1,
      visorGlow: 1.5,
    ),
  ),
  AtlasAnimationDef(
    id: 'confetti_party_pop',
    name: 'Party Popper',
    category: 'Joy, Celebration & Dance',
    icon: '🎉',
    durationSec: 2.2,
    expr: AtlasExpression.laugh,
    particle: AtlasParticleBurstType.confetti,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.48,
      sx: 1.0 + _bell(p) * 0.16,
      sy: 1.0 - _bell(p) * 0.1,
      handLY: 0.5,
      handRY: 0.5,
      starScale: 2.0,
    ),
  ),
  AtlasAnimationDef(
    id: 'moonwalk_slide',
    name: 'Moonwalk Glide',
    category: 'Joy, Celebration & Dance',
    icon: '🕺',
    durationSec: 2.6,
    expr: AtlasExpression.cool,
    particle: AtlasParticleBurstType.music,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.sin(p * math.pi * 2) * 0.48,
      y: (p * 6 % 1.0) * 0.12,
      rotZ: -0.15,
      spinY: 0.3,
      handRX: -0.2,
      handRY: 0.12,
    ),
  ),
  AtlasAnimationDef(
    id: 'starlight_waltz',
    name: 'Starlight Waltz',
    category: 'Joy, Celebration & Dance',
    icon: '💫',
    durationSec: 2.8,
    expr: AtlasExpression.love,
    particle: AtlasParticleBurstType.music,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.cos(p * math.pi * 2) * 0.28,
      y: _bell(p) * 0.24,
      rotZ: math.sin(p * math.pi * 2) * 0.18,
      spinY: p * math.pi * 2,
    ),
  ),
  AtlasAnimationDef(
    id: 'super_trampoline',
    name: 'Super Trampoline',
    category: 'Joy, Celebration & Dance',
    icon: '🚀',
    durationSec: 2.2,
    expr: AtlasExpression.star,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) {
      final b = _bell(p);
      return AtlasKinematicFrame(
        y: b * 0.72,
        sx: 1.0 - b * 0.14,
        sy: 1.0 + b * 0.24,
      );
    },
  ),
  AtlasAnimationDef(
    id: 'rainbow_aura_twirl',
    name: 'Prism Twirl',
    category: 'Joy, Celebration & Dance',
    icon: '🌈',
    durationSec: 2.4,
    expr: AtlasExpression.happy,
    particle: AtlasParticleBurstType.confetti,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.32,
      spinY: p * math.pi * 4,
      ringSpd: 4.5,
      visorGlow: 1.75,
    ),
  ),
  AtlasAnimationDef(
    id: 'rock_headbang',
    name: 'Rock Concert',
    category: 'Joy, Celebration & Dance',
    icon: '🎸',
    durationSec: 2.4,
    expr: AtlasExpression.cool,
    particle: AtlasParticleBurstType.lightning,
    evaluate: (t, p) => AtlasKinematicFrame(
      rotZ: math.sin(p * math.pi * 8) * 0.22,
      y: math.sin(p * math.pi * 8).abs() * 0.14,
      ear: math.sin(t * 24) * 0.26,
      visorGlow: 1.45,
    ),
  ),
  AtlasAnimationDef(
    id: 'ballet_pirouette',
    name: 'Ballet Pirouette',
    category: 'Joy, Celebration & Dance',
    icon: '🩰',
    durationSec: 2.3,
    expr: AtlasExpression.wink,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.4,
      spinY: p * math.pi * 6,
      sx: 0.9,
      sy: 1.12,
      handLY: 0.55,
      handRY: 0.55,
    ),
  ),
  AtlasAnimationDef(
    id: 'firework_finale',
    name: 'Firework Burst',
    category: 'Joy, Celebration & Dance',
    icon: '🎆',
    durationSec: 2.5,
    expr: AtlasExpression.mindblown,
    particle: AtlasParticleBurstType.confetti,
    // Two-stage rocket: ascends tightly until p = 0.4, then bursts rings/stars wide.
    evaluate: (t, p) => AtlasKinematicFrame(
      y: p < 0.4 ? (p / 0.4) * 0.55 : (1.0 - p) * 0.5,
      ringScale: p > 0.4 ? 1.5 : 0.8,
      starScale: p > 0.4 ? 2.4 : 1.0,
      visorGlow: 1.9,
    ),
  ),

  // 4. Playful, Funny & Quirky (10)
  AtlasAnimationDef(
    id: 'peek_a_boo',
    name: 'Peek-a-Boo!',
    category: 'Playful, Funny & Quirky',
    icon: '🫣',
    durationSec: 2.5,
    expr: AtlasExpression.surprised,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) {
      // Cover the face first, then fling hands outward after p = 0.55 to reveal.
      final open = p > 0.55;
      return AtlasKinematicFrame(
        y: open ? 0.25 : -0.1,
        handLX: open ? -0.2 : 0.48,
        handRX: open ? 0.2 : -0.48,
        handLY: 0.22,
        handRY: 0.22,
      );
    },
  ),
  AtlasAnimationDef(
    id: 'jelly_wobble',
    name: 'Marshmallow Squish',
    category: 'Playful, Funny & Quirky',
    icon: '🍮',
    durationSec: 2.1,
    expr: AtlasExpression.cat,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) {
      // (1.0 - p) dampens the wobble over time; inverse sx/sy preserves body volume.
      final w = math.sin(p * math.pi * 6) * (1.0 - p) * 0.28;
      return AtlasKinematicFrame(sx: 1.0 + w, sy: 1.0 - w);
    },
  ),
  AtlasAnimationDef(
    id: 'dizzy_spiral',
    name: 'Dizzy Spin-Out',
    category: 'Playful, Funny & Quirky',
    icon: '😵‍💫',
    durationSec: 2.4,
    expr: AtlasExpression.dizzy,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.cos(p * math.pi * 6) * 0.2,
      y: math.sin(p * math.pi * 6) * 0.14,
      rotZ: math.sin(p * math.pi * 6) * 0.24,
      ringSpd: 4.0,
    ),
  ),
  AtlasAnimationDef(
    id: 'zero_g_tumble',
    name: 'Zero-G Tumble',
    category: 'Playful, Funny & Quirky',
    icon: '🛸',
    durationSec: 2.8,
    expr: AtlasExpression.surprised,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.52,
      rotZ: p * math.pi * 2,
      spinY: p * math.pi * 2,
      ringSpd: 0.25,
    ),
  ),
  AtlasAnimationDef(
    id: 'sneaky_tiptoe',
    name: 'Sneaky Tiptoe',
    category: 'Playful, Funny & Quirky',
    icon: '🥷',
    durationSec: 2.6,
    expr: AtlasExpression.smirk,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.sin(p * math.pi * 2) * 0.42,
      y: -0.06 + math.sin(p * math.pi * 8).abs() * 0.08,
      rotZ: math.sin(p * math.pi * 2) * 0.14,
    ),
  ),
  AtlasAnimationDef(
    id: 'dramatic_faint',
    name: 'Dramatic Faint',
    category: 'Playful, Funny & Quirky',
    icon: '🎭',
    durationSec: 2.5,
    expr: AtlasExpression.dizzy,
    particle: AtlasParticleBurstType.steam,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * -0.45,
      rotZ: _bell(p) * 1.15,
      handLY: -0.35,
      handRY: 0.2,
    ),
  ),
  AtlasAnimationDef(
    id: 'sneeze_rocket',
    name: 'Achoo! Launch',
    category: 'Playful, Funny & Quirky',
    icon: '🤧',
    durationSec: 2.2,
    expr: AtlasExpression.surprised,
    particle: AtlasParticleBurstType.steam,
    evaluate: (t, p) {
      // Phase 1 (wind-up): crouch and widen before sneezing.
      if (p < 0.45) {
        return AtlasKinematicFrame(
          y: -p * 0.18,
          sx: 1.0 + p * 0.18,
          sy: 1.0 - p * 0.18,
        );
      }
      // Phase 2 (launch): blast upward along a half-sine arc with recoil tilt.
      final blast = math.sin((p - 0.45) / 0.55 * math.pi);
      return AtlasKinematicFrame(
        y: blast * 0.65,
        rotZ: -blast * 0.35,
        sx: 0.9,
        sy: 1.2,
      );
    },
  ),
  AtlasAnimationDef(
    id: 'balloon_puff',
    name: 'Puff Balloon',
    category: 'Playful, Funny & Quirky',
    icon: '🎈',
    durationSec: 2.5,
    expr: AtlasExpression.shy,
    particle: AtlasParticleBurstType.steam,
    evaluate: (t, p) {
      // Inflate uniformly on both axes while floating upward like a balloon.
      final puff = _bell(p) * 0.3;
      return AtlasKinematicFrame(
        y: _bell(p) * 0.4,
        sx: 1.0 + puff,
        sy: 1.0 + puff,
      );
    },
  ),
  AtlasAnimationDef(
    id: 'cat_stretch_purr',
    name: 'Kitty Stretch',
    category: 'Playful, Funny & Quirky',
    icon: '🐱',
    durationSec: 2.4,
    expr: AtlasExpression.cat,
    particle: AtlasParticleBurstType.hearts,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * -0.1,
      sx: 1.0 + _bell(p) * 0.18,
      sy: 1.0 - _bell(p) * 0.14,
      ear: math.sin(t * 10) * 0.25,
    ),
  ),
  AtlasAnimationDef(
    id: 'glitch_teleport',
    name: 'Glitch Warp',
    category: 'Playful, Funny & Quirky',
    icon: '👾',
    durationSec: 2.0,
    expr: AtlasExpression.matrix,
    particle: AtlasParticleBurstType.cyber,
    // Rapid jitter combined with a mid-act vertical stretch simulates a digital warp.
    evaluate: (t, p) => AtlasKinematicFrame(
      x: (math.sin(t * 60) > 0.5 ? 1 : -1) * 0.14 * _bell(p),
      sx: (p > 0.4 && p < 0.6) ? 0.3 : 1.0,
      sy: (p > 0.4 && p < 0.6) ? 1.5 : 1.0,
      visorGlow: 1.85,
    ),
  ),

  // 5. Emotions & Reactions (10)
  AtlasAnimationDef(
    id: 'surprised_jump',
    name: 'Startled Jump',
    category: 'Emotions & Reactions',
    icon: '⚡',
    durationSec: 1.7,
    expr: AtlasExpression.surprised,
    particle: AtlasParticleBurstType.lightning,
    // Quick vertical pop in the first half of the act, then holds alert posture.
    evaluate: (t, p) => AtlasKinematicFrame(
      y: p < 0.5 ? math.sin(p * math.pi * 2) * 0.55 : 0.0,
      sx: 0.9,
      sy: 1.18,
      handLY: 0.35,
      handRY: 0.35,
      ear: 0.4,
    ),
  ),
  AtlasAnimationDef(
    id: 'mind_blown',
    name: 'Mind Blown!',
    category: 'Emotions & Reactions',
    icon: '🤯',
    durationSec: 2.3,
    expr: AtlasExpression.mindblown,
    particle: AtlasParticleBurstType.shockwave,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.3,
      sx: 1.0 + _bell(p) * 0.16,
      sy: 1.0 + _bell(p) * 0.16,
      handLX: -0.35,
      handRX: 0.35,
      handLY: 0.48,
      handRY: 0.48,
      ringScale: 1.45,
      visorGlow: 1.9,
    ),
  ),
  AtlasAnimationDef(
    id: 'sleepy_nap',
    name: 'Cozy Catnap',
    category: 'Emotions & Reactions',
    icon: '💤',
    durationSec: 3.0,
    expr: AtlasExpression.sleepy,
    particle: AtlasParticleBurstType.zzz,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: -0.18 + math.sin(t * 2.2) * 0.05,
      rotZ: 0.16 + _bell(p) * 0.1,
      ringSpd: 0.18,
      visorGlow: 0.45,
    ),
  ),
  AtlasAnimationDef(
    id: 'grumpy_steam',
    name: 'Grumpy Puff',
    category: 'Emotions & Reactions',
    icon: '😤',
    durationSec: 2.2,
    expr: AtlasExpression.angry,
    particle: AtlasParticleBurstType.steam,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.sin(t * 40) * 0.04 * _bell(p),
      sx: 1.08,
      sy: 0.95,
      ear: -0.35,
      visorGlow: 1.55,
    ),
  ),
  AtlasAnimationDef(
    id: 'sad_raincloud',
    name: 'Rainy Empathy',
    category: 'Emotions & Reactions',
    icon: '🌧️',
    durationSec: 2.6,
    expr: AtlasExpression.sad,
    particle: AtlasParticleBurstType.rain,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * -0.22,
      rotZ: 0.1,
      ringSpd: 0.3,
      visorGlow: 0.65,
    ),
  ),
  AtlasAnimationDef(
    id: 'scared_shiver',
    name: 'Tiny Shiver',
    category: 'Emotions & Reactions',
    icon: '🥶',
    durationSec: 2.0,
    expr: AtlasExpression.cry,
    particle: AtlasParticleBurstType.lightning,
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.sin(t * 50) * 0.06 * _bell(p),
      y: -0.1,
      sx: 0.93,
      sy: 0.95,
    ),
  ),
  AtlasAnimationDef(
    id: 'cool_shades_flex',
    name: 'Cool Vibes',
    category: 'Emotions & Reactions',
    icon: '😎',
    durationSec: 2.3,
    expr: AtlasExpression.cool,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.16,
      rotZ: _bell(p) * -0.14,
      handRY: 0.15,
      handRX: -0.2,
      visorGlow: 1.4,
    ),
  ),
  AtlasAnimationDef(
    id: 'proud_hero_pose',
    name: 'Heroic Pose',
    category: 'Emotions & Reactions',
    icon: '🦸',
    durationSec: 2.3,
    expr: AtlasExpression.smirk,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.34,
      sx: 1.07,
      sy: 1.1,
      handLX: -0.1,
      handLY: -0.2,
      handRX: 0.1,
      handRY: -0.2,
      starScale: 1.9,
    ),
  ),
  AtlasAnimationDef(
    id: 'curious_head_tilt',
    name: 'Curious Tilt',
    category: 'Emotions & Reactions',
    icon: '🧐',
    durationSec: 2.1,
    expr: AtlasExpression.surprised,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      rotZ: _bell(p) * 0.34,
      ear: _bell(p) * 0.35,
    ),
  ),
  AtlasAnimationDef(
    id: 'love_struck_float',
    name: 'Starstruck Crush',
    category: 'Emotions & Reactions',
    icon: '😍',
    durationSec: 2.5,
    expr: AtlasExpression.love,
    particle: AtlasParticleBurstType.hearts,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.28 + math.sin(t * 4) * 0.08,
      rotZ: math.sin(p * math.pi * 2) * 0.12,
      visorGlow: 1.5,
    ),
  ),

  // 6. Cosmic & Magic Acts (6)
  AtlasAnimationDef(
    id: 'supernova_burst',
    name: 'Supernova Burst',
    category: 'Cosmic & Magic Acts',
    icon: '💥',
    durationSec: 2.5,
    expr: AtlasExpression.star,
    particle: AtlasParticleBurstType.shockwave,
    evaluate: (t, p) {
      // Phase 1 (implosion): shrink body and orbital ring to build tension.
      if (p < 0.4) {
        return AtlasKinematicFrame(
          sx: 1.0 - p * 0.45,
          sy: 1.0 - p * 0.45,
          ringScale: 0.55,
          visorGlow: 2.0,
        );
      }
      // Phase 2 (supernova): rapidly expand body, ring, star, and ring speed.
      final ex = math.sin((p - 0.4) / 0.6 * math.pi);
      return AtlasKinematicFrame(
        sx: 1.0 + ex * 0.22,
        sy: 1.0 + ex * 0.22,
        ringScale: 1.65,
        starScale: 2.5,
        ringSpd: 6.0,
        visorGlow: 2.1,
      );
    },
  ),
  AtlasAnimationDef(
    id: 'black_hole_vortex',
    name: 'Gravity Vortex',
    category: 'Cosmic & Magic Acts',
    icon: '🌀',
    durationSec: 2.6,
    expr: AtlasExpression.dizzy,
    particle: AtlasParticleBurstType.shockwave,
    evaluate: (t, p) => AtlasKinematicFrame(
      spinY: p * math.pi * 6,
      sx: 1.0 - _bell(p) * 0.22,
      sy: 1.0 + _bell(p) * 0.22,
      ringSpd: 8.5,
      ringScale: 1.25,
    ),
  ),
  AtlasAnimationDef(
    id: 'shooting_star_dash',
    name: 'Meteor Dash',
    category: 'Cosmic & Magic Acts',
    icon: '🌠',
    durationSec: 2.1,
    expr: AtlasExpression.star,
    particle: AtlasParticleBurstType.stars,
    // Sweep side-to-side while tilting into the horizontal velocity vector.
    evaluate: (t, p) => AtlasKinematicFrame(
      x: math.sin(p * math.pi * 2) * 0.65,
      y: math.cos(p * math.pi * 2).abs() * 0.3,
      rotZ: -0.4 * math.cos(p * math.pi * 2),
      starScale: 2.1,
      visorGlow: 1.85,
    ),
  ),
  AtlasAnimationDef(
    id: 'galaxy_ring_expand',
    name: 'Galaxy Pulse',
    category: 'Cosmic & Magic Acts',
    icon: '🪐',
    durationSec: 2.6,
    expr: AtlasExpression.normal,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.28,
      ringScale: 1.0 + _bell(p) * 0.85,
      ringSpd: 4.5,
    ),
  ),
  AtlasAnimationDef(
    id: 'crystal_shield',
    name: 'Crystal Shield',
    category: 'Cosmic & Magic Acts',
    icon: '🛡️',
    durationSec: 2.4,
    expr: AtlasExpression.cool,
    particle: AtlasParticleBurstType.cyber,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.16,
      handLX: 0.2,
      handRX: -0.2,
      handLRot: 1.4,
      handRRot: -1.4,
      ringScale: 1.32,
      visorGlow: 1.65,
    ),
  ),
  AtlasAnimationDef(
    id: 'northstar_ascension',
    name: 'Northstar Ascension',
    category: 'Cosmic & Magic Acts',
    icon: '⭐',
    durationSec: 2.8,
    expr: AtlasExpression.star,
    particle: AtlasParticleBurstType.stars,
    evaluate: (t, p) => AtlasKinematicFrame(
      y: _bell(p) * 0.55,
      spinY: p * math.pi * 2,
      starScale: 2.4,
      ringSpd: 4.0,
      visorGlow: 1.9,
    ),
  ),
];

/// Maps legacy `MochiAction` snake_case names to modern `AtlasAnimationDef.id` values.
const Map<String, String> kLegacyToAtlasActMap = {
  'typing_curious': 'speed_typing',
  'swim_pulse': 'hyper_loading_orbit',
  'celebrate_twirl': 'rainbow_aura_twirl',
  'excited_hop': 'excited_hop',
  'wave_tentacles': 'wave_bounce',
  'startled_shake': 'surprised_jump',
  'boop': 'jelly_wobble',
};

/// Resolves either a modern act ID or a legacy action name to an `AtlasAnimationDef`.
///
/// Returns `null` when `actionOrId` is empty, `'idle'`, or unrecognized.
AtlasAnimationDef? resolveAtlasAct(String actionOrId) {
  // Treat empty or idle triggers as having no active one-shot animation.
  if (actionOrId.isEmpty || actionOrId == 'idle') return null;
  // Translate legacy action IDs first before scanning the modern act catalog.
  final mappedId = kLegacyToAtlasActMap[actionOrId] ?? actionOrId;
  for (final act in kAtlasAnimations) {
    if (act.id == mappedId) return act;
  }
  return null;
}

/// Scores `text` against keyword rules and returns matching `AtlasAnimationDef` candidates.
///
/// Falls back to the full `kAtlasAnimations` catalog if no keywords match.
List<AtlasAnimationDef> matchAtlasActsForPrompt(String text) {
  // Normalize text into lowercase and split out alphanumeric words for exact matching.
  final lower = text.toLowerCase();
  final words = lower
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toSet();

  // Multi-word phrases match as substrings; short tokens require whole-word match
  // (e.g., so 'hi' doesn't match 'this'), while 4+ char keys allow substrings too.
  bool matchesKey(String key) {
    if (key.contains(' ')) return lower.contains(key);
    if (words.contains(key)) return true;
    return key.length >= 4 && lower.contains(key);
  }

  // Keyword rules map prompt topics to either a category (`cat`) or explicit act IDs (`ids`).
  const rules = <({List<String> keys, String? cat, List<String>? ids})>[
    (
      keys: ['hi', 'hello', 'hey', 'morning', 'afternoon', 'evening', 'greet', 'welcome'],
      cat: 'Greetings & Affection',
      ids: null,
    ),
    (
      keys: ['love', 'cute', 'kiss', 'hug', 'heart', 'sweet', 'aww', 'adorable', 'thanks', 'thank you'],
      cat: null,
      ids: ['blow_kiss', 'warm_hug_lean', 'heartbeat_float', 'love_struck_float', 'shy_blush_hide'],
    ),
    (
      keys: [
        'code', 'debug', 'bug', 'typescript', 'python', 'flutter', 'react', 'next', 'api',
        'exam', 'study', 'attendance', 'timetable', 'schedule', 'assignment', 'notes',
        'calculate', 'think', 'idea',
      ],
      cat: 'Thinking, Coding & Work',
      ids: null,
    ),
    (
      keys: ['party', 'celebrate', 'win', 'yay', 'congrats', 'dance', 'music', 'awesome', 'bounty', 'passed'],
      cat: 'Joy, Celebration & Dance',
      ids: null,
    ),
    (
      keys: ['joke', 'funny', 'laugh', 'lol', 'haha', 'silly', 'trick', 'cat', 'purr'],
      cat: 'Playful, Funny & Quirky',
      ids: null,
    ),
    (
      keys: ['sleep', 'tired', 'exhausted', 'nap', 'night', 'bed', 'relax', 'calm'],
      cat: null,
      ids: ['sleepy_nap', 'zen_focus_levitate'],
    ),
    (
      keys: ['sad', 'sorry', 'cry', 'bad', 'lonely', 'missed', 'fail', 'warning', 'overdue'],
      cat: null,
      ids: ['sad_raincloud', 'warm_hug_lean', 'scared_shiver'],
    ),
    (
      keys: ['angry', 'mad', 'annoyed', 'frustrated', 'grumpy', 'error'],
      cat: null,
      ids: ['grumpy_steam', 'dramatic_faint'],
    ),
    (
      keys: ['wow', 'whoa', 'omg', 'surprised', 'mind', 'crazy', 'shock'],
      cat: null,
      ids: ['mind_blown', 'surprised_jump', 'idea_spark_burst'],
    ),
    (
      keys: ['magic', 'cosmic', 'space', 'star', 'galaxy', 'universe', 'supernova', 'atlas', 'northstar'],
      cat: 'Cosmic & Magic Acts',
      ids: null,
    ),
  ];

  // Select the single rule with the highest number of keyword hits.
  List<AtlasAnimationDef>? bestPool;
  var bestScore = 0;
  for (final rule in rules) {
    var score = 0;
    for (final k in rule.keys) {
      if (matchesKey(k)) score++;
    }
    if (score > bestScore) {
      bestScore = score;
      if (rule.ids != null) {
        bestPool = kAtlasAnimations.where((a) => rule.ids!.contains(a.id)).toList();
      } else if (rule.cat != null) {
        bestPool = kAtlasAnimations.where((a) => a.category == rule.cat).toList();
      }
    }
  }
  // Fallback: return all animations when no rule matched or resolved pool is empty.
  return (bestPool != null && bestPool.isNotEmpty) ? bestPool : kAtlasAnimations;
}

// Shared PRNG instance for randomizing mascot reactions across prompts.
final math.Random _atlasRand = math.Random();

/// Picks a random `AtlasAnimationDef` from `pool`, avoiding `recentIds` when possible.
///
/// Falls back to `pool` (or `kAtlasAnimations` if `pool` is empty) when every
/// candidate act was already played recently.
AtlasAnimationDef pickRandomAtlasAct(
  List<AtlasAnimationDef> pool, [
  List<String> recentIds = const [],
]) {
  // Guard against empty pools, then prefer acts not recently triggered.
  final safePool = pool.isNotEmpty ? pool : kAtlasAnimations;
  final fresh = safePool.where((a) => !recentIds.contains(a.id)).toList();
  final candidates = fresh.isNotEmpty ? fresh : safePool;
  return candidates[_atlasRand.nextInt(candidates.length)];
}
