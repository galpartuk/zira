import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';
import 'line_icons.dart';

/// Pick the app's look: arena (default), neon or classic, and dark / light.
/// Saved on this device.
Future<void> showLookSheet(BuildContext context) =>
    showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _LookSheet());

class _LookSheet extends StatelessWidget {
  const _LookSheet();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Looks.instance,
      builder: (context, _) {
        final l = Looks.instance;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(S.t.lookTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                for (final (style, name, body, swatch) in [
                  (
                    LookStyle.arena,
                    S.t.lookArena,
                    S.t.lookArenaBody,
                    const [Color(0xFF16203A), Color(0xFF5AA9FF), Color(0xFFFF7A66)],
                  ),
                  (
                    LookStyle.neon,
                    S.t.lookNeon,
                    S.t.lookNeonBody,
                    const [Color(0xFF050816), Color(0xFF39E6FF), Color(0xFFFF5BD6)],
                  ),
                  (
                    LookStyle.classic,
                    S.t.lookClassic,
                    S.t.lookClassicBody,
                    const [Color(0xFF0C0F14), Color(0xFF3DB8F5), Color(0xFFFF6B4A)],
                  ),
                ])
                  _StyleCard(
                    key: ValueKey('look-${style.name}'),
                    name: name,
                    body: style == LookStyle.neon && l.light ? '$body · ${S.t.lookNeonDarkOnly}' : body,
                    swatch: swatch,
                    selected: l.style == style,
                    onTap: () => l.setStyle(style),
                  ),
                const SizedBox(height: 4),
                SwitchListTile(
                  key: const ValueKey('look-light'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(S.t.lightLook),
                  value: l.light,
                  onChanged: l.setLight,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StyleCard extends StatelessWidget {
  final String name;
  final String body;
  final List<Color> swatch;
  final bool selected;
  final VoidCallback onTap;
  const _StyleCard({
    super.key,
    required this.name,
    required this.body,
    required this.swatch,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? Z.blue.withValues(alpha: .12) : Z.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? Z.blue : Colors.transparent, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // A tiny preview: the background with the two player colours.
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: swatch[0], borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LineIcon(Glyph.die, size: 18, color: swatch[1]),
                      const SizedBox(width: 2),
                      LineIcon(Glyph.life, size: 18, color: swatch[2]),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(body, style: TextStyle(color: Z.muted, fontSize: 12.5, height: 1.3)),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle_rounded, color: Z.blue),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
