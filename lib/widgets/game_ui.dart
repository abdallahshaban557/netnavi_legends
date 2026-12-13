import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Shared cyberpunk fighting-game palette & typographic presets.
class GameColors {
  static const Color voidBg = Color(0xFF040812);
  static const Color panelDark = Color(0xD8071224);
  static const Color panelSurface = Color(0xFF0B1830);
  static const Color panelRaised = Color(0xFF102242);
  static const Color cyan = Color(0xFF00E5FF);
  static const Color crimson = Color(0xFFFF2A5F);
  static const Color gold = Color(0xFFFFD166);
  static const Color emerald = Color(0xFF00FF9C);
  static const Color violet = Color(0xFFB388FF);
}

class GameText {
  static TextStyle display(
    double size, {
    Color color = Colors.white,
    Color? glowColor,
    double letterSpacing = 1.6,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      fontStyle: FontStyle.italic,
      letterSpacing: letterSpacing,
      color: color,
      height: 1.05,
      shadows: [
        const Shadow(color: Color(0xCC000000), blurRadius: 8, offset: Offset(0, 2)),
        if (glowColor != null) Shadow(color: glowColor.withValues(alpha: 0.75), blurRadius: 14),
      ],
    );
  }

  static TextStyle label(
    double size, {
    Color color = GameColors.cyan,
    double letterSpacing = 1.3,
  }) {
    return TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle mono(
    double size, {
    Color color = Colors.white,
    FontWeight weight = FontWeight.w800,
  }) {
    return TextStyle(
      fontFamily: 'monospace',
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

/// Builds a chamfered polygon path with diagonal 45° cut corners.
Path buildChamferPath(
  Size size, {
  double cutTL = 12,
  double cutTR = 0,
  double cutBR = 12,
  double cutBL = 0,
}) {
  final w = size.width;
  final h = size.height;
  final maxCut = math.min(w, h) * 0.45;
  final tl = cutTL.clamp(0.0, maxCut);
  final tr = cutTR.clamp(0.0, maxCut);
  final br = cutBR.clamp(0.0, maxCut);
  final bl = cutBL.clamp(0.0, maxCut);

  return Path()
    ..moveTo(tl, 0)
    ..lineTo(w - tr, 0)
    ..lineTo(w, tr)
    ..lineTo(w, h - br)
    ..lineTo(w - br, h)
    ..lineTo(bl, h)
    ..lineTo(0, h - bl)
    ..lineTo(0, tl)
    ..close();
}

class ChamferClipper extends CustomClipper<Path> {
  const ChamferClipper({
    this.cutTL = 12,
    this.cutTR = 0,
    this.cutBR = 12,
    this.cutBL = 0,
  });

  final double cutTL;
  final double cutTR;
  final double cutBR;
  final double cutBL;

  @override
  Path getClip(Size size) => buildChamferPath(
        size,
        cutTL: cutTL,
        cutTR: cutTR,
        cutBR: cutBR,
        cutBL: cutBL,
      );

  @override
  bool shouldReclip(covariant ChamferClipper old) =>
      old.cutTL != cutTL ||
      old.cutTR != cutTR ||
      old.cutBR != cutBR ||
      old.cutBL != cutBL;
}

class _ChamferBorderPainter extends CustomPainter {
  const _ChamferBorderPainter({
    required this.borderColor,
    required this.strokeWidth,
    required this.cutTL,
    required this.cutTR,
    required this.cutBR,
    required this.cutBL,
    required this.showCornerBrackets,
    required this.bracketColor,
  });

  final Color borderColor;
  final double strokeWidth;
  final double cutTL;
  final double cutTR;
  final double cutBR;
  final double cutBL;
  final bool showCornerBrackets;
  final Color bracketColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildChamferPath(
      size,
      cutTL: cutTL,
      cutTR: cutTR,
      cutBR: cutBR,
      cutBL: cutBL,
    );

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawPath(path, borderPaint);

    if (showCornerBrackets) {
      final bLen = math.min(16.0, math.min(size.width, size.height) * 0.25);
      final bracketPaint = Paint()
        ..color = bracketColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.square;

      // Top-right crisp L bracket
      if (cutTR == 0) {
        canvas.drawLine(Offset(size.width - bLen, 1), Offset(size.width - 1, 1), bracketPaint);
        canvas.drawLine(Offset(size.width - 1, 1), Offset(size.width - 1, bLen), bracketPaint);
      }
      // Bottom-left crisp L bracket
      if (cutBL == 0) {
        canvas.drawLine(Offset(1, size.height - bLen), Offset(1, size.height - 1), bracketPaint);
        canvas.drawLine(Offset(1, size.height - 1), Offset(bLen, size.height - 1), bracketPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChamferBorderPainter old) =>
      old.borderColor != borderColor ||
      old.strokeWidth != strokeWidth ||
      old.cutTL != cutTL ||
      old.cutTR != cutTR ||
      old.cutBR != cutBR ||
      old.cutBL != cutBL ||
      old.showCornerBrackets != showCornerBrackets ||
      old.bracketColor != bracketColor;
}

/// Angled chamfered sci-fi HUD panel with glowing border and corner brackets.
class GameHudFrame extends StatelessWidget {
  const GameHudFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.backgroundColor = GameColors.panelDark,
    this.gradient,
    this.accentColor = GameColors.cyan,
    this.borderAlpha = 0.45,
    this.strokeWidth = 1.2,
    this.cutTL = 12,
    this.cutTR = 0,
    this.cutBR = 12,
    this.cutBL = 0,
    this.showCornerBrackets = true,
    this.glowShadow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Gradient? gradient;
  final Color accentColor;
  final double borderAlpha;
  final double strokeWidth;
  final double cutTL;
  final double cutTR;
  final double cutBR;
  final double cutBL;
  final bool showCornerBrackets;
  final bool glowShadow;

  @override
  Widget build(BuildContext context) {
    final content = ClipPath(
      clipper: ChamferClipper(cutTL: cutTL, cutTR: cutTR, cutBR: cutBR, cutBL: cutBL),
      child: CustomPaint(
        foregroundPainter: _ChamferBorderPainter(
          borderColor: accentColor.withValues(alpha: borderAlpha),
          strokeWidth: strokeWidth,
          cutTL: cutTL,
          cutTR: cutTR,
          cutBR: cutBR,
          cutBL: cutBL,
          showCornerBrackets: showCornerBrackets,
          bracketColor: accentColor,
        ),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: gradient == null ? backgroundColor : null,
            gradient: gradient,
          ),
          child: child,
        ),
      ),
    );

    if (!glowShadow) return content;
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.22),
            blurRadius: 20,
            spreadRadius: 1,
          ),
        ],
      ),
      child: content,
    );
  }
}

/// High-impact tactile fighting-game button with cut corners, hover glow,
/// diagonal metallic sheen, and spring press feedback.
class GameActionButton extends StatefulWidget {
  const GameActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.accentColor = GameColors.cyan,
    this.filled = true,
    this.compact = false,
    this.hero = false,
    this.prominentOutline = false,
    this.width,
    this.height,
    this.cutSize = 10,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color accentColor;
  final bool filled;
  final bool compact;
  final bool hero;
  final bool prominentOutline;
  final double? width;
  final double? height;
  final double cutSize;

  @override
  State<GameActionButton> createState() => _GameActionButtonState();
}

class _GameActionButtonState extends State<GameActionButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final accent = enabled ? widget.accentColor : Colors.white24;
    final isBrightFill = widget.filled && enabled && accent.computeLuminance() > 0.42;
    final filledFg = isBrightFill ? const Color(0xFF040812) : Colors.white;
    final padH = widget.width != null ? 14.0 : (widget.hero ? 28.0 : (widget.compact ? 14.0 : 22.0));
    final padV = widget.height != null ? 0.0 : (widget.hero ? 14.0 : (widget.compact ? 9.0 : 13.0));
    final showShadow = enabled && (widget.filled || widget.prominentOutline || _hovered);
    final shadowAlpha = widget.hero
        ? (_hovered ? 0.68 : (widget.filled ? 0.48 : 0.36))
        : (_hovered ? 0.55 : 0.30);
    final shadowBlur = widget.hero ? (_hovered ? 26.0 : 18.0) : (_hovered ? 18.0 : 10.0);

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _pressed = false);
                widget.onPressed?.call();
              }
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.96 : (_hovered && enabled ? 1.025 : 1.0),
          duration: const Duration(milliseconds: 110),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              boxShadow: showShadow
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: shadowAlpha),
                        blurRadius: shadowBlur,
                        spreadRadius: widget.hero ? 1.0 : 0.0,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: ClipPath(
              clipper: ChamferClipper(cutTL: widget.cutSize, cutBR: widget.cutSize),
              child: CustomPaint(
                foregroundPainter: _ChamferBorderPainter(
                  borderColor: widget.filled
                      ? Colors.white.withValues(alpha: _hovered ? 0.85 : (widget.hero ? 0.55 : 0.40))
                      : accent.withValues(alpha: _hovered ? 1.0 : (widget.prominentOutline ? 0.92 : 0.75)),
                  strokeWidth: widget.hero ? 1.9 : (widget.filled ? 1.4 : 1.5),
                  cutTL: widget.cutSize,
                  cutTR: 0,
                  cutBR: widget.cutSize,
                  cutBL: 0,
                  showCornerBrackets: false,
                  bracketColor: accent,
                ),
                child: Container(
                  width: widget.width,
                  height: widget.height,
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
                  decoration: BoxDecoration(
                    gradient: widget.filled
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(accent, Colors.white, _hovered ? 0.24 : 0.14)!,
                              accent,
                              Color.lerp(accent, Colors.black, 0.28)!,
                            ],
                          )
                        : LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: widget.prominentOutline
                                ? [
                                    accent.withValues(alpha: _hovered ? 0.44 : 0.30),
                                    Color.lerp(accent, const Color(0xFF06162E), 0.70)!,
                                    const Color(0xEA071934),
                                  ]
                                : [
                                    accent.withValues(alpha: _hovered ? 0.30 : 0.16),
                                    const Color(0xCC071326),
                                  ],
                          ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          size: widget.hero ? 20 : (widget.compact ? 15 : 18),
                          color: widget.filled ? filledFg : accent,
                        ),
                        SizedBox(width: widget.hero ? 9 : 7),
                      ],
                      Text(
                        widget.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: widget.hero ? 15.5 : (widget.compact ? 11.5 : 13.5),
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: widget.hero ? 1.6 : 1.2,
                          color: widget.filled ? filledFg : (enabled ? Colors.white : Colors.white38),
                          shadows: (widget.filled && !isBrightFill) || widget.prominentOutline
                              ? [
                                  const Shadow(color: Color(0xBB000000), blurRadius: 5),
                                  if (widget.prominentOutline)
                                    Shadow(color: accent.withValues(alpha: 0.55), blurRadius: 10),
                                ]
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slanted arcade navigation tab with glowing bottom energy rail.
class GameModeTab extends StatelessWidget {
  const GameModeTab({
    super.key,
    required this.code,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.accentColor = GameColors.cyan,
  });

  final String code;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: ClipPath(
          clipper: const ChamferClipper(cutTL: 8, cutBR: 8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        accentColor.withValues(alpha: 0.30),
                        accentColor.withValues(alpha: 0.10),
                      ],
                    )
                  : null,
              color: selected ? null : const Color(0xFF0A172D),
              border: Border(
                bottom: BorderSide(
                  color: selected ? accentColor : Colors.white12,
                  width: selected ? 2.5 : 1.0,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  code,
                  style: GameText.mono(
                    10,
                    color: selected ? accentColor : Colors.white38,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  icon,
                  size: 14,
                  color: selected ? accentColor : Colors.white54,
                ),
                const SizedBox(width: 6),
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    letterSpacing: 1.0,
                    color: selected ? Colors.white : Colors.white60,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Skewed arcade fighting-game segmented energy bar (for stats & gauges).
class GameSegmentedGauge extends StatelessWidget {
  const GameSegmentedGauge({
    super.key,
    required this.filled,
    this.total = 5,
    this.color = GameColors.cyan,
    this.height = 7,
  });

  final int filled;
  final int total;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Transform(
      transform: Matrix4.skewX(-0.24),
      alignment: Alignment.center,
      child: Row(
        children: List.generate(total, (i) {
          final isLit = i < filled;
          return Expanded(
            child: Container(
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: isLit ? color : const Color(0xFF132440),
                boxShadow: isLit
                    ? [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 5)]
                    : null,
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Skewed continuous fighting-game progress bar (for Battle HP, Custom & EX gauges).
class GameSkewBar extends StatelessWidget {
  const GameSkewBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 11,
    this.reverseFill = false,
  });

  final double value;
  final Color color;
  final double height;
  final bool reverseFill;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return Transform(
      transform: Matrix4.skewX(reverseFill ? 0.24 : -0.24),
      alignment: Alignment.center,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF0E1D36),
          border: Border.all(color: Colors.white24, width: 1.0),
        ),
        child: Align(
          alignment: reverseFill ? Alignment.centerRight : Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: clamped,
            heightFactor: 1.0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(color, Colors.white, 0.28)!,
                    color,
                    Color.lerp(color, Colors.black, 0.22)!,
                  ],
                ),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.65), blurRadius: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Subtle non-interactive sci-fi scanline & HUD edge frame overlay (cached once via RepaintBoundary).
class GameScanlineOverlay extends StatelessWidget {
  const GameScanlineOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ScanlinePainter(),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _ScanlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0x0A00E5FF)
      ..strokeWidth = 1.0;

    // Faint tactical CRT scanlines every 4px
    for (double y = 0; y < size.height; y += 4.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Subtle viewport corner reticle ticks
    final tickPaint = Paint()
      ..color = const Color(0x3800E5FF)
      ..strokeWidth = 1.5;
    const m = 8.0;
    const l = 18.0;
    // Top-left
    canvas.drawLine(const Offset(m, m), const Offset(m + l, m), tickPaint);
    canvas.drawLine(const Offset(m, m), const Offset(m, m + l), tickPaint);
    // Top-right
    canvas.drawLine(Offset(size.width - m - l, m), Offset(size.width - m, m), tickPaint);
    canvas.drawLine(Offset(size.width - m, m), Offset(size.width - m, m + l), tickPaint);
    // Bottom-left
    canvas.drawLine(Offset(m, size.height - m), Offset(m + l, size.height - m), tickPaint);
    canvas.drawLine(Offset(m, size.height - m - l), Offset(m, size.height - m), tickPaint);
    // Bottom-right
    canvas.drawLine(Offset(size.width - m - l, size.height - m), Offset(size.width - m, size.height - m), tickPaint);
    canvas.drawLine(Offset(size.width - m, size.height - m - l), Offset(size.width - m, size.height - m), tickPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Miniature 5×3 tactical range grid showing where a Battle Chip hits
/// relative to your Navi's tile `(row: 1, col: 0)`.
class ChipRangeGrid extends StatelessWidget {
  const ChipRangeGrid({
    super.key,
    required this.hitCells,
    required this.accentColor,
    this.isSelf = false,
    this.isLockOn = false,
    this.cellSize = 9.0,
    this.label,
  });

  final Set<(int, int)> hitCells;
  final Color accentColor;
  final bool isSelf;
  final bool isLockOn;
  final double cellSize;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final grid = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF050C1B),
        border: Border.all(color: const Color(0x3300E5FF), width: 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < 3; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var c = 0; c < 5; c++) _buildCell(r, c),
              ],
            ),
        ],
      ),
    );

    if (label == null) return grid;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        grid,
        const SizedBox(height: 3),
        Text(
          label!,
          style: GameText.mono(8.5, color: accentColor),
        ),
      ],
    );
  }

  Widget _buildCell(int r, int c) {
    final isOrigin = r == 1 && c == 0;
    final isHit = hitCells.contains((r, c));
    final isEnemySide = c >= 2;

    Color fill;
    Color border;
    if (isHit) {
      fill = accentColor.withValues(alpha: 0.85);
      border = Colors.white.withValues(alpha: 0.9);
    } else if (isOrigin) {
      fill = const Color(0xFF1565C0);
      border = GameColors.cyan;
    } else {
      fill = isEnemySide ? const Color(0xFF221022) : const Color(0xFF0D203C);
      border = isEnemySide ? const Color(0x44FF2A5F) : const Color(0x3300E5FF);
    }

    return Container(
      width: cellSize,
      height: cellSize,
      margin: const EdgeInsets.all(0.8),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border, width: 0.7),
        boxShadow: isHit
            ? [BoxShadow(color: accentColor.withValues(alpha: 0.6), blurRadius: 3)]
            : null,
      ),
      child: isOrigin
          ? Center(
              child: Container(
                width: cellSize * 0.45,
                height: cellSize * 0.45,
                decoration: BoxDecoration(
                  color: isSelf ? Colors.white : GameColors.cyan,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : (isLockOn && isHit
              ? Center(
                  child: Container(
                    width: cellSize * 0.42,
                    height: cellSize * 0.42,
                    decoration: const BoxDecoration(
                      color: Color(0xFF040812),
                      shape: BoxShape.circle,
                    ),
                  ),
                )
              : null),
    );
  }
}

