import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's visual style (1.8, Gal + Aviv): [arena] = refined dark with a
/// textured gradient and tinted icon tiles (the default), [neon] = glowing
/// line icons on a network-grid night background, [classic] = the 1.6 look.
enum LookStyle { arena, neon, classic }

/// Dark by default; light is the player's choice, and so is the style. Saved on the device.
class Looks extends ChangeNotifier {
  Looks._();
  static final instance = Looks._();
  static const key = 'zira.theme';
  static const styleKey = 'zira.style';

  bool light = false;
  LookStyle style = LookStyle.arena;

  /// Every style has a dark and a light version.
  LookStyle get effective => style;
  bool get neon => effective == LookStyle.neon;
  bool get classic => effective == LookStyle.classic;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    light = p.getString(key) == 'light';
    style = LookStyle.values.asNameMap()[p.getString(styleKey)] ?? LookStyle.arena;
    notifyListeners();
  }

  Future<void> toggle() => setLight(!light);

  Future<void> setLight(bool v) async {
    light = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(key, light ? 'light' : 'dark');
  }

  Future<void> setStyle(LookStyle v) async {
    style = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(styleKey, v.name);
  }
}

class _Palette {
  final Color ink, surface, raised, line, text, muted, accent, onAccent, blue, coral, win, danger, amber;
  const _Palette({
    required this.ink,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.blue,
    required this.coral,
    required this.win,
    required this.danger,
    required this.amber,
  });
}

/// Classic (1.6) dark.
const _dark = _Palette(
  ink: Color(0xFF0C0F14),
  surface: Color(0xFF161B23),
  raised: Color(0xFF1E2530),
  line: Color(0xFF2A323F),
  text: Color(0xFFF2F4F7),
  muted: Color(0xFF8C95A5),
  accent: Color(0xFFF2F4F7),
  onAccent: Color(0xFF0C0F14),
  blue: Color(0xFF3DB8F5),
  coral: Color(0xFFFF6B4A),
  win: Color(0xFF4FD08A),
  danger: Color(0xFFF0524A),
  amber: Color(0xFFF2B84B),
);

const _arenaDark = _Palette(
  ink: Color(0xFF0F1628),
  surface: Color(0xFF172038),
  raised: Color(0xFF212B46),
  line: Color(0xFF2B3654),
  text: Color(0xFFEEF2F8),
  muted: Color(0xFF8F9AB2),
  accent: Color(0xFFEEF2F8),
  onAccent: Color(0xFF0D1220),
  blue: Color(0xFF5AA9FF),
  coral: Color(0xFFFF7A66),
  win: Color(0xFF3FD48B),
  danger: Color(0xFFF0524A),
  amber: Color(0xFFF5B93D),
);

const _neonDark = _Palette(
  ink: Color(0xFF050816),
  surface: Color(0xFF0B1230),
  raised: Color(0xFF121B42),
  line: Color(0xFF1E2C5C),
  text: Color(0xFFEAF6FF),
  muted: Color(0xFF8391BC),
  accent: Color(0xFF39E6FF),
  onAccent: Color(0xFF04101A),
  blue: Color(0xFF39E6FF),
  coral: Color(0xFFFF5BD6),
  win: Color(0xFF4DFFA6),
  danger: Color(0xFFFF4D6D),
  amber: Color(0xFFFFD34D),
);

/// Neon by day: white-violet paper, deep cyan / magenta lines.
const _neonLight = _Palette(
  ink: Color(0xFFF5F4FF),
  surface: Color(0xFFFFFFFF),
  raised: Color(0xFFECEBFA),
  line: Color(0xFFD9D6F0),
  text: Color(0xFF15132E),
  muted: Color(0xFF5E5B82),
  accent: Color(0xFF0B7FA0),
  onAccent: Color(0xFFFFFFFF),
  blue: Color(0xFF0891B2),
  coral: Color(0xFFC81E8E),
  win: Color(0xFF0E9A5C),
  danger: Color(0xFFE11D48),
  amber: Color(0xFFB7791F),
);

const _light = _Palette(
  ink: Color(0xFFF3F5F8),
  surface: Color(0xFFFFFFFF),
  raised: Color(0xFFE8ECF1),
  line: Color(0xFFD3D9E1),
  text: Color(0xFF12161C),
  muted: Color(0xFF5E6877),
  accent: Color(0xFF12161C),
  onAccent: Color(0xFFFFFFFF),
  blue: Color(0xFF0F7FC2),
  coral: Color(0xFFD9482A),
  win: Color(0xFF16864A),
  danger: Color(0xFFC7332B),
  amber: Color(0xFF9A6408),
);

/// Colour tokens, following the chosen look. The two player colours are the
/// app's identity (a duel): blue is player A / bottom / me, coral is player B
/// / top / the opponent. They are used everywhere a "side" exists.
class Z {
  static _Palette get _p {
    final l = Looks.instance;
    if (l.light) return l.style == LookStyle.neon ? _neonLight : _light;
    return switch (l.effective) {
      LookStyle.arena => _arenaDark,
      LookStyle.neon => _neonDark,
      LookStyle.classic => _dark,
    };
  }

  static Color get ink => _p.ink; // background
  static Color get surface => _p.surface; // cards
  static Color get raised => _p.raised; // inputs, chips
  static Color get line => _p.line; // borders
  static Color get text => _p.text;
  static Color get muted => _p.muted;
  static Color get accent => _p.accent; // primary action
  static Color get onAccent => _p.onAccent;
  static Color get blue => _p.blue;
  static Color get coral => _p.coral;
  static Color get win => _p.win;
  static Color get danger => _p.danger;
  static Color get amber => _p.amber; // waiting / unconfirmed

  static const tabular = [FontFeature.tabularFigures()];

  /// Big numbers (clock, table numbers, scores): narrow scoreboard digits.
  static const digits = 'BarlowCondensed';
}

ThemeData buildTheme() {
  final scheme = ColorScheme(
    brightness: Looks.instance.light ? Brightness.light : Brightness.dark,
    primary: Z.accent,
    onPrimary: Z.onAccent,
    secondary: Z.blue,
    onSecondary: Z.onAccent,
    tertiary: Z.coral,
    onTertiary: Z.onAccent,
    error: Z.danger,
    onError: Colors.white,
    surface: Z.ink,
    onSurface: Z.text,
    surfaceContainerLowest: Z.ink,
    surfaceContainerLow: Z.surface,
    surfaceContainer: Z.surface,
    surfaceContainerHigh: Z.raised,
    surfaceContainerHighest: Z.raised,
    onSurfaceVariant: Z.muted,
    outline: Z.line,
    outlineVariant: Z.line,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Rubik');
  // Arena / neon paint a backdrop behind every page (see [Backdrop]); the
  // pages themselves are see-through. Classic keeps the flat colour.
  final painted = !Looks.instance.classic;
  const transitions = _BackdropTransitions();
  return base.copyWith(
    scaffoldBackgroundColor: painted ? Colors.transparent : Z.ink,
    pageTransitionsTheme: painted
        ? const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: transitions,
              TargetPlatform.iOS: transitions,
              TargetPlatform.windows: transitions,
              TargetPlatform.linux: transitions,
              TargetPlatform.macOS: transitions,
              TargetPlatform.fuchsia: transitions,
            },
          )
        : null,
    textTheme: base.textTheme.apply(bodyColor: Z.text, displayColor: Z.text),
    appBarTheme: AppBarTheme(
      backgroundColor: painted ? Colors.transparent : Z.ink,
      foregroundColor: Z.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Rubik', fontSize: 20, fontWeight: FontWeight.w600, color: Z.text),
    ),
    cardTheme: CardThemeData(
      color: Z.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        side: painted ? BorderSide(color: Z.line.withValues(alpha: .7)) : BorderSide.none,
      ),
    ),
    dividerTheme: DividerThemeData(color: Z.line, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Z.raised,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Z.accent, width: 1.5),
      ),
      labelStyle: TextStyle(color: Z.muted),
      hintStyle: TextStyle(color: Z.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(fontFamily: 'Rubik', fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        foregroundColor: Z.text,
        side: BorderSide(color: Z.line),
        textStyle: const TextStyle(fontFamily: 'Rubik', fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: Z.line)),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w600)),
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Z.accent : Z.raised),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Z.onAccent : Z.text),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Z.raised,
      side: BorderSide(color: Z.line),
      labelStyle: TextStyle(fontFamily: 'Rubik', color: Z.text, fontWeight: FontWeight.w600),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Z.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: Z.surface),
    floatingActionButtonTheme: painted
        ? FloatingActionButtonThemeData(
            backgroundColor: Z.accent,
            foregroundColor: Z.onAccent,
            elevation: 0,
            focusElevation: 0,
            hoverElevation: 0,
            highlightElevation: 0,
          )
        : null,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Z.raised,
      contentTextStyle: TextStyle(fontFamily: 'Rubik', color: Z.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: painted ? Z.ink.withValues(alpha: .92) : Z.surface,
      indicatorColor: painted ? Z.blue.withValues(alpha: .16) : Z.raised,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? (painted ? Z.blue : Z.accent) : Z.muted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Rubik',
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: s.contains(WidgetState.selected) ? Z.accent : Z.muted,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Z.accent,
      unselectedLabelColor: Z.muted,
      indicatorColor: painted ? Z.blue : Z.accent,
      dividerColor: Z.line,
      labelStyle: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 15),
      unselectedLabelStyle: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w600, fontSize: 15),
      tabAlignment: TabAlignment.start,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Z.onAccent : Z.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Z.accent : Z.raised),
    ),
  );
}

/// Every page gets its own backdrop, so a page sliding in covers the one below.
class _BackdropTransitions extends PageTransitionsBuilder {
  const _BackdropTransitions();
  static const _inner = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _inner.buildTransitions(route, context, animation, secondaryAnimation, Backdrop(child: child));
}

/// The page background of the current look: a textured blue-slate gradient
/// (arena), glows over a faint network of nodes (neon), or the flat colour.
class Backdrop extends StatelessWidget {
  final Widget child;
  const Backdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = Looks.instance;
    if (l.classic) return ColoredBox(color: Z.ink, child: child);
    final neon = l.neon;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Z.ink,
        gradient: neon
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: l.light
                    ? const [Color(0xFFF7F9FC), Color(0xFFECF0F5)]
                    : const [Color(0xFF16203A), Color(0xFF0F1628), Color(0xFF0B101D)],
                stops: l.light ? null : const [0, .45, 1],
              ),
      ),
      child: CustomPaint(painter: neon ? _NeonPainter(l.light) : _ArenaPainter(l.light), child: child),
    );
  }
}

class _ArenaPainter extends CustomPainter {
  final bool light;
  const _ArenaPainter(this.light);

  @override
  void paint(Canvas canvas, Size size) {
    // Fine diagonal grain, barely visible.
    final p = Paint()
      ..color = (light ? Colors.black : Colors.white).withValues(alpha: .02)
      ..strokeWidth = 2;
    for (var x = -size.height; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_ArenaPainter old) => old.light != light;
}

class _NeonPainter extends CustomPainter {
  final bool light;
  const _NeonPainter(this.light);

  static const _tile = 120.0;
  static const _nodes = [Offset(10, 20), Offset(70, 50), Offset(110, 10), Offset(50, 110), Offset(118, 90)];
  static const _links = [(0, 1), (1, 2), (1, 3), (1, 4)];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-1, -1),
          radius: 1.3,
          colors: [
            const Color(0xFF39E6FF).withValues(alpha: light ? .16 : .14),
            const Color(0x0039E6FF),
          ],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(1, 1),
          radius: 1.1,
          colors: [
            const Color(0xFFFF5BD6).withValues(alpha: light ? .10 : .11),
            const Color(0x00FF5BD6),
          ],
        ).createShader(rect),
    );
    // A tile of linked nodes, repeated: the "network".
    // By day the network is drawn in pale violet ink instead of light.
    final net = light ? const Color(0xFF6D5BD0) : const Color(0xFF39E6FF);
    final line = Paint()
      ..color = net.withValues(alpha: light ? .10 : .09)
      ..strokeWidth = 1;
    final dot = Paint()..color = net.withValues(alpha: light ? .22 : .2);
    for (var y = 0.0; y < size.height; y += _tile) {
      for (var x = 0.0; x < size.width; x += _tile) {
        final o = Offset(x, y);
        for (final (a, b) in _links) {
          canvas.drawLine(_nodes[a] + o, _nodes[b] + o, line);
        }
        for (var i = 0; i < _nodes.length; i++) {
          canvas.drawCircle(_nodes[i] + o, i == 1 ? 2 : 1.4, dot);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_NeonPainter old) => old.light != light;
}

/// On a wide screen (the web app on a computer or a tablet held sideways) the
/// app is a centred column, like a phone, on the look's backdrop: lists and
/// buttons stretched over 1400 px read badly. Phones are untouched.
class AppFrame extends StatelessWidget {
  final Widget child;
  const AppFrame({super.key, required this.child});

  static const maxWidth = 600.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth + 120) return child;
    return Backdrop(
      child: Center(
        child: Container(
          width: maxWidth,
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: Z.line.withValues(alpha: .6)),
              end: BorderSide(color: Z.line.withValues(alpha: .6)),
            ),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 40)],
          ),
          child: MediaQuery(
            data: mq.copyWith(size: Size(maxWidth, mq.size.height)),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}
