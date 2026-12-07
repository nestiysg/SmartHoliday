import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// The calm page behind the glass cards (Glass theme, as in My Wallet's glass_background.dart):
/// the page colour with a faint mint glow at the top left and a softer one at the right.
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glow = AppColors.dark ? const Color(0xFF2F5A43).withValues(alpha: 0.45) : const Color(0xFFD9EFE2);
    final side = AppColors.dark ? const Color(0xFF34403A).withValues(alpha: 0.30) : const Color(0xFFE6EEE9);
    return Stack(
      children: [
        // the page colour on its own: a BoxDecoration ignores its colour once it has a gradient
        Positioned.fill(child: ColoredBox(color: AppColors.bg)),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: const Alignment(-1.1, -1.05), radius: 1.1, colors: [glow, AppColors.bg.withValues(alpha: 0)]),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(center: const Alignment(1.2, 0.1), radius: 0.9, colors: [side, AppColors.bg.withValues(alpha: 0)]),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class GlassTab {
  const GlassTab(this.icon, this.label, {this.action = false});
  final IconData icon;
  final String label;

  /// Opens a page instead of becoming the shown tab (Plan): drawn as a small glossy green button.
  final bool action;
}

/// The floating frosted tab bar (Glass theme, as in My Wallet's glass_tab_bar.dart): a pill over
/// the content, which scrolls behind it; the highlight springs to the chosen tab and follows a
/// finger drag (let go to open that tab).
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({super.key, required this.tabs, required this.selected, required this.onSelect});
  final List<GlassTab> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  static const height = 64.0;

  /// How much room the bar takes at the bottom (for the last item of a list to clear it).
  static double room(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return height + (bottom > 0 ? bottom : 12) + 12;
  }

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar> {
  double? _dragX;

  int _indexAt(double x, double w) => (x / w).floor().clamp(0, widget.tabs.length - 1);

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom > 0 ? bottom : 12),
      child: Container(
        height: GlassTabBar.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.45 : 0.12), blurRadius: 24, offset: const Offset(0, 8))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.07)]
                      : [Colors.white.withValues(alpha: 0.85), Colors.white.withValues(alpha: 0.62)],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.18 : 0.9)),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth / widget.tabs.length;
                  final dragging = _dragX != null;
                  final left = dragging ? (_dragX! - w / 2).clamp(0.0, c.maxWidth - w) : widget.selected * w;
                  final active = dragging ? _indexAt(_dragX!, w) : widget.selected;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => widget.onSelect(_indexAt(d.localPosition.dx, w)),
                    onHorizontalDragStart: (d) => setState(() => _dragX = d.localPosition.dx),
                    onHorizontalDragUpdate: (d) => setState(() => _dragX = d.localPosition.dx),
                    onHorizontalDragEnd: (_) {
                      final i = _indexAt(_dragX ?? 0, w);
                      setState(() => _dragX = null);
                      widget.onSelect(i);
                    },
                    onHorizontalDragCancel: () => setState(() => _dragX = null),
                    child: Stack(
                      children: [
                        AnimatedPositioned(
                          duration: dragging ? Duration.zero : const Duration(milliseconds: 420),
                          curve: Curves.easeOutBack,
                          left: left + 4,
                          width: w - 8,
                          top: 4,
                          bottom: 4,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 200),
                            scale: dragging ? 1.06 : 1,
                            child: DecoratedBox(
                              key: const Key('glass-tab-highlight'),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                color: dark ? Colors.black.withValues(alpha: 0.38) : AppColors.green.withValues(alpha: 0.16),
                                border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.06 : 0.7)),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < widget.tabs.length; i++) Expanded(child: _TabItem(tab: widget.tabs[i], active: i == active)),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.tab, required this.active});
  final GlassTab tab;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? (AppColors.dark ? Colors.white : const Color(0xFF166534)) : AppColors.muted;
    return Semantics(
      button: true,
      selected: active && !tab.action,
      label: tab.label,
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (tab.action)
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.selectedGloss, boxShadow: AppColors.greenGlow),
              child: Icon(tab.icon, color: Colors.white, size: 22),
            )
          else
            AnimatedScale(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              scale: active ? 1.12 : 1,
              child: Icon(tab.icon, size: 24, color: color),
            ),
          const SizedBox(height: 3),
          Text(tab.label, maxLines: 1, style: body(11, color: tab.action ? AppColors.ink : color, weight: active ? FontWeight.w800 : FontWeight.w700).copyWith(height: 1.1)),
        ],
      ),
    );
  }
}
