import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'models.dart';
import 'motion.dart';
import 'storage_usage.dart';

// Obsidian Folio palette: deep OLED-ready obsidian surfaces paired with
// warm antique champagne gold and crisp slate neutrals.
const ink = Color(0xff090c11);
const surfaceRecessed = Color(0xff0e131b);
const panel = Color(0xff131a24);
const panelElevated = Color(0xff192331);
const gold = Color(0xffe2c27d);
const goldDeep = Color(0xffb69148);
const inkText = Color(0xfff2f4f8);
const muted = Color(0xff94a3b8);
const dimText = Color(0xff5d6b7e);
const strokeSubtle = Color(0x14ffffff);
const strokeBorder = Color(0xff1e2938);
const sageGreen = Color(0xff6fd1a8);
const skyBlue = Color(0xff7cc4fa);
const crimsonAccent = Color(0xffd9788a);

const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

TextStyle serifStyle({
  double fontSize = 24,
  FontWeight fontWeight = FontWeight.w500,
  double? height,
  double? letterSpacing,
  Color? color,
  FontStyle fontStyle = FontStyle.normal,
  List<FontFeature>? fontFeatures,
}) => TextStyle(
  fontFamily: 'ReaderSerif',
  fontSize: fontSize,
  fontWeight: fontWeight,
  height: height,
  letterSpacing: letterSpacing,
  color: color ?? inkText,
  fontStyle: fontStyle,
  fontFeatures: fontFeatures,
);

ThemeData readerTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: gold,
        brightness: Brightness.dark,
        surface: ink,
        primary: gold,
        secondary: const Color(0xff9ab8d3),
      ).copyWith(
        surface: ink,
        surfaceContainerLowest: ink,
        surfaceContainerLow: surfaceRecessed,
        surfaceContainer: panel,
        surfaceContainerHigh: panelElevated,
        surfaceContainerHighest: const Color(0xff222f40),
        primary: gold,
        onPrimary: ink,
        primaryContainer: const Color(0xff282319),
        onPrimaryContainer: gold,
        secondary: const Color(0xff9ab8d3),
        secondaryContainer: const Color(0xff1d2736),
        onSecondaryContainer: gold,
        onSurface: inkText,
        onSurfaceVariant: muted,
        outline: const Color(0xff2b384b),
        outlineVariant: strokeBorder,
        error: const Color(0xfff87171),
      );
  return ThemeData(
    fontFamily: 'ReaderRoboto',
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: ink,
    canvasColor: ink,
    appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      foregroundColor: inkText,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 20,
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: strokeSubtle),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: strokeSubtle,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: 'ReaderRoboto',
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
          letterSpacing: .1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: inkText,
        side: const BorderSide(color: Color(0x24ffffff)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: 'ReaderRoboto',
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: gold,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'ReaderRoboto',
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surfaceRecessed,
      selectedColor: gold.withValues(alpha: .16),
      disabledColor: surfaceRecessed.withValues(alpha: .5),
      side: const BorderSide(color: strokeSubtle),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      labelStyle: const TextStyle(
        fontFamily: 'ReaderRoboto',
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: inkText,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'ReaderRoboto',
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: gold,
      ),
      checkmarkColor: gold,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return ink;
        return muted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return gold;
        return surfaceRecessed;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return const Color(0x28ffffff);
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceRecessed,
      hintStyle: const TextStyle(color: dimText),
      labelStyle: const TextStyle(color: muted),
      floatingLabelStyle: const TextStyle(
        color: gold,
        fontWeight: FontWeight.w600,
      ),
      prefixIconColor: muted,
      suffixIconColor: muted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0x1affffff)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0x1affffff)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: gold, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xfff87171)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xfff87171), width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Color(0xff0d131c),
      indicatorColor: Color(0x22e2c27d),
      height: 70,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: gold,
      linearTrackColor: Color(0xff1e2938),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: panelElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: strokeSubtle),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: panelElevated,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: Color(0xff3c4c63),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: panelElevated,
      contentTextStyle: const TextStyle(
        fontFamily: 'ReaderRoboto',
        color: inkText,
        fontSize: 13.5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0x1fffffff)),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// Centers page content comfortably on tablets while staying full-width on
/// phones.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = 720,
  });
  final Widget child;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Entries animate once, never restart as download progress updates. Honor the
/// system's reduced-motion setting and cancel delayed starts when disposed.
class MotionEntry extends StatefulWidget {
  const MotionEntry({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay;
  @override
  State<MotionEntry> createState() => _MotionEntryState();
}

class _MotionEntryState extends State<MotionEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutQuart,
  );
  Timer? _timer;
  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _timer?.cancel();
      _controller.value = 1;
      _started = true;
    } else if (!_started) {
      _started = true;
      _timer = Timer(Duration(milliseconds: widget.delay), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _animation,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, .035),
        end: Offset.zero,
      ).animate(_animation),
      child: widget.child,
    ),
  );
}

/// Elevated obsidian surface with a subtle top specular sheen, optional warm
/// gold accent wash, and refined hairline border.
class ReaderPanel extends StatelessWidget {
  const ReaderPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.accent = false,
    this.margin = const EdgeInsets.only(bottom: 14),
    this.radius = 22,
    this.accentColor,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool accent;
  final EdgeInsetsGeometry margin;
  final double radius;
  final Color? accentColor;
  @override
  Widget build(BuildContext context) {
    final tint = accentColor ?? gold;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: accent
              ? [
                  Color.lerp(panelElevated, tint, .13)!,
                  panel,
                  const Color(0xff101620),
                ]
              : const [Color(0xff161f2c), panel, Color(0xff10161f)],
          stops: const [0, .55, 1],
        ),
        border: Border.all(
          color: accent ? tint.withValues(alpha: .32) : strokeSubtle,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Soft tinted squircle container for leading icons in settings, cards, and
/// activity rows.
class IconCapsule extends StatelessWidget {
  const IconCapsule(
    this.icon, {
    super.key,
    this.color = gold,
    this.size = 38,
    this.iconSize = 19,
    this.radius = 12,
  });
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withValues(alpha: .20), color.withValues(alpha: .07)],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: color.withValues(alpha: .22)),
    ),
    child: Icon(icon, size: iconSize, color: color),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
    child: Row(
      children: [
        Container(
          width: 3,
          height: 11,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [gold, goldDeep],
            ),
          ),
        ),
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.8,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class StatusPill extends StatelessWidget {
  const StatusPill(
    this.label, {
    super.key,
    this.icon = Icons.public,
    this.ready = false,
    this.color,
  });
  final String label;
  final IconData icon;
  final bool ready;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? (ready ? sageGreen : gold);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: c.withValues(alpha: .22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: c),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: c,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sculpted hardcover book cover for Lord of the Mysteries (I) and Circle of
/// Inevitability (II), rendered vector-crisp at any DPI.
class BookCoverArt extends StatelessWidget {
  const BookCoverArt({
    super.key,
    required this.book,
    this.width = 76,
    this.height = 104,
    this.compact = false,
  });
  final String book;
  final double width;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isLotm = book == 'lotm';
    final accent = isLotm ? gold : crimsonAccent;
    final topColor = isLotm
        ? const Color(0xff1e3142)
        : const Color(0xff3c1f2b);
    final midColor = isLotm
        ? const Color(0xff111c29)
        : const Color(0xff23131b);
    final bottomColor = isLotm
        ? const Color(0xff090e16)
        : const Color(0xff120a10);
    final radius = compact ? 10.0 : 13.0;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(radius * .45),
          bottomLeft: Radius.circular(radius * .45),
          topRight: Radius.circular(radius),
          bottomRight: Radius.circular(radius),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, midColor, bottomColor],
        ),
        border: Border.all(color: accent.withValues(alpha: .40)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: .14),
            blurRadius: compact ? 8 : 16,
            offset: const Offset(0, 6),
          ),
          const BoxShadow(
            color: Color(0x66000000),
            blurRadius: 10,
            offset: Offset(2, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(radius * .45),
          bottomLeft: Radius.circular(radius * .45),
          topRight: Radius.circular(radius),
          bottomRight: Radius.circular(radius),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _BookCoverPainter(isLotm: isLotm, accent: accent),
            ),
            // Realistic book spine shadow + specular crease.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: compact ? 6 : 9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: .42),
                      Colors.white.withValues(alpha: .10),
                      Colors.black.withValues(alpha: .28),
                      Colors.transparent,
                    ],
                    stops: const [0, .35, .65, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: compact ? 3 : 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isLotm
                        ? Icons.visibility_outlined
                        : Icons.hourglass_bottom_rounded,
                    size: compact ? 18 : 26,
                    color: accent,
                  ),
                  SizedBox(height: compact ? 3 : 8),
                  Text(
                    isLotm ? 'I' : 'II',
                    style: serifStyle(
                      fontSize: compact ? 13 : 20,
                      fontWeight: FontWeight.w600,
                      color: accent,
                      height: 1,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookCoverPainter extends CustomPainter {
  _BookCoverPainter({required this.isLotm, required this.accent});
  final bool isLotm;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .54, size.height * .46);
    // Soft radial aura behind the emblem.
    canvas.drawCircle(
      center,
      size.width * .62,
      Paint()
        ..shader = RadialGradient(
          colors: [accent.withValues(alpha: .22), accent.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: size.width * .62)),
    );
    // Delicate filigree rings.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = accent.withValues(alpha: .20);
    canvas.drawCircle(center, size.width * .38, ringPaint);
    canvas.drawCircle(
      center,
      size.width * .54,
      ringPaint..color = accent.withValues(alpha: .10),
    );
    // Subtle inner frame.
    final inset = size.width >= 60 ? 6.5 : 4.0;
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        inset + 3,
        inset,
        size.width - inset,
        size.height - inset,
      ),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = accent.withValues(alpha: .26),
    );
    // Subtle starlight ticks on cardinal points for LOTM, diagonal arcs for COI.
    final tickPaint = Paint()
      ..strokeWidth = .9
      ..color = accent.withValues(alpha: .32);
    final r1 = size.width * .42;
    final r2 = size.width * .48;
    for (var i = 0; i < 4; i++) {
      final a = (isLotm ? 0 : math.pi / 4) + i * math.pi / 2;
      canvas.drawLine(
        center + Offset(math.cos(a), math.sin(a)) * r1,
        center + Offset(math.cos(a), math.sin(a)) * r2,
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_BookCoverPainter old) =>
      old.isLotm != isLotm || old.accent != accent;
}

class StorageCard extends StatelessWidget {
  const StorageCard(this.usage, {super.key, this.onRefresh});
  final StorageUsage usage;
  final VoidCallback? onRefresh;
  @override
  Widget build(BuildContext context) {
    final other = (usage.total - usage.downloads).clamp(0, usage.total);
    final dlShare = usage.total > 0
        ? (usage.downloads / usage.total).clamp(0.0, 1.0)
        : 0.0;
    final otherShare = usage.total > 0
        ? (other / usage.total).clamp(0.0, 1.0)
        : 0.0;
    return ReaderPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconCapsule(Icons.storage_rounded, size: 36, iconSize: 18),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'On your phone',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      'App files and saved data',
                      style: TextStyle(color: muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (onRefresh != null)
                IconButton(
                  tooltip: 'Refresh storage usage',
                  onPressed: onRefresh,
                  style: IconButton.styleFrom(
                    backgroundColor: surfaceRecessed,
                    side: const BorderSide(color: strokeSubtle),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            formatBytes(usage.total, gb: true),
            style: serifStyle(
              fontSize: 38,
              fontWeight: FontWeight.w500,
              letterSpacing: -1.0,
              height: 1.05,
              fontFeatures: tabularFigures,
            ),
          ),
          const SizedBox(height: 16),
          // Segmented storage breakdown bar (gold = downloads, skyBlue = app).
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 8,
              color: surfaceRecessed,
              child: usage.total <= 0
                  ? null
                  : Row(
                      children: [
                        if (dlShare > 0)
                          Expanded(
                            flex: math.max(1, (dlShare * 1000).round()),
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [goldDeep, gold],
                                ),
                              ),
                            ),
                          ),
                        if (dlShare > 0 && otherShare > 0)
                          const SizedBox(width: 2),
                        if (otherShare > 0)
                          Expanded(
                            flex: math.max(1, (otherShare * 1000).round()),
                            child: Container(
                              color: skyBlue.withValues(alpha: .72),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: surfaceRecessed,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: strokeSubtle),
            ),
            child: Wrap(
              spacing: 22,
              runSpacing: 12,
              children: [
                Metric(
                  'Downloads',
                  formatBytes(usage.downloads),
                  dotColor: gold,
                ),
                Metric(
                  'App + other data',
                  formatBytes(other),
                  dotColor: skyBlue,
                ),
                if (usage.free > 0)
                  Metric(
                    'Device space free',
                    formatBytes(usage.free, gb: true),
                    dotColor: sageGreen,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Metric extends StatelessWidget {
  const Metric(this.label, this.value, {super.key, this.dotColor});
  final String label, value;
  final Color? dotColor;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              style: const TextStyle(color: muted, fontSize: 11),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          fontFeatures: tabularFigures,
        ),
      ),
    ],
  );
}

class DownloadCard extends StatelessWidget {
  const DownloadCard({
    super.key,
    required this.edition,
    required this.status,
    required this.queued,
    required this.busy,
    required this.onDownload,
    required this.onRemove,
    required this.onVerify,
    required this.onRead,
  });
  final Edition edition;
  final DownloadStatus status;
  final bool queued, busy;
  final VoidCallback onDownload, onRemove, onVerify, onRead;
  @override
  Widget build(BuildContext context) {
    final s = status;
    final illustrations = s.phase == 'Downloading illustrations';
    final progress = illustrations
        ? (s.imagesTotal == 0 ? 1.0 : s.imagesDone / s.imagesTotal)
        : (s.total == 0 ? 0.0 : s.done / s.total);
    final phaseLabel = s.active
        ? s.phase
        : s.complete
        ? 'Ready for offline reading'
        : queued && busy
        ? 'Queued'
        : s.phase;
    return ReaderPanel(
      accent: s.active || s.complete,
      accentColor: s.complete ? sageGreen : gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BookCoverArt(
                book: edition.book,
                width: 44,
                height: 58,
                compact: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      edition.title,
                      style: serifStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      edition.language,
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (s.complete)
                const Icon(
                  Icons.check_circle_rounded,
                  color: sageGreen,
                  size: 22,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  phaseLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: s.active || s.complete
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: s.complete
                        ? sageGreen
                        : s.active
                        ? gold
                        : muted,
                  ),
                ),
              ),
              Text(
                '${s.done}/${s.total}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: inkText,
                  fontFeatures: tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GlowBar(
            value: progress.clamp(0, 1).toDouble(),
            height: 6,
            colors: s.complete
                ? const [Color(0xff429d79), sageGreen]
                : const [goldDeep, gold],
            track: surfaceRecessed,
            shimmer: s.active,
          ),
          if (illustrations)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${s.imagesDone}/${s.imagesTotal} illustrations',
                style: const TextStyle(
                  fontSize: 12,
                  color: muted,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: surfaceRecessed,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: strokeSubtle),
            ),
            child: Wrap(
              spacing: 22,
              runSpacing: 12,
              children: [
                Metric('Saved', formatBytes(s.bytes)),
                if (s.active)
                  Metric(
                    illustrations ? 'Estimated total' : 'Est. chapters only',
                    s.estimatedBytes > 0
                        ? '~${formatBytes(s.estimatedBytes)}'
                        : 'Calculating…',
                  ),
                if (s.active)
                  Metric(
                    illustrations ? 'Time remaining' : 'Chapters remaining',
                    formatEta(s.etaSeconds),
                  ),
                if (s.active && s.bytesPerSecond > 0)
                  Metric('Transfer rate', '${formatBytes(s.bytesPerSecond)}/s'),
              ],
            ),
          ),
          if (s.active && !illustrations)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Illustrations follow the chapters. Estimates adjust as files arrive.',
                style: TextStyle(color: muted, fontSize: 11, height: 1.4),
              ),
            ),
          if (s.missingImages > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                '${s.missingImages} illustration(s) are unavailable on the website.',
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ),
          if (s.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.error.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.error.withValues(alpha: .25),
                  ),
                ),
                child: Text(
                  s.error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!s.complete && !s.active)
                FilledButton.icon(
                  onPressed: busy ? null : onDownload,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(s.done > 0 ? 'Resume' : 'Download'),
                ),
              if (s.complete)
                FilledButton.icon(
                  onPressed: onRead,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Read'),
                ),
              if (s.complete)
                OutlinedButton(
                  onPressed: busy ? null : onVerify,
                  child: const Text('Verify files'),
                ),
              if (s.done > 0 && !s.active)
                TextButton(
                  onPressed: busy ? null : onRemove,
                  child: const Text('Remove'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
