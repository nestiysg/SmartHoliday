import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../app/theme.dart';

/// Nestiy's poses: the official 3D renders (WebSite repo, brand/nestiy/3d), made into
/// assets/nestiy/*.webp by tools/make_nestiy.py. [travel] is the flying render.
enum NestiyPose { front, hello, talking, thinking, idea, pointing, wink, flying, travel, celebrate, party, oops, sleeping, rest }

/// Nestiy, the Smart Holiday guide.
class Nestiy extends StatelessWidget {
  const Nestiy(this.pose, {super.key, this.size = 140});
  final NestiyPose pose;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/nestiy/${pose.name}.webp',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    semanticLabel: 'Nestiy',
  );
}

/// The soft sky panel Nestiy floats in, with a few stars.
class SkyPanel extends StatelessWidget {
  const SkyPanel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.radius = 30});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: CustomPaint(
      painter: _Stars(AppColors.star),
      child: Padding(padding: padding, child: child),
    ),
  );
}

class _Stars extends CustomPainter {
  _Stars(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.sky);
    final rnd = math.Random(3);
    for (var i = 0; i < 9; i++) {
      final c = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      if (i % 3 == 0) {
        drawSparkle(canvas, c, 5 + rnd.nextDouble() * 4, color.withValues(alpha: 0.9));
      } else {
        canvas.drawCircle(c, 1.6 + rnd.nextDouble() * 1.4, Paint()..color = color.withValues(alpha: 0.85));
      }
    }
  }

  @override
  bool shouldRepaint(_Stars old) => old.color != color;
}

/// A four-point twinkle.
void drawSparkle(Canvas canvas, Offset c, double r, Color color) {
  final k = r * 0.22;
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(path, Paint()..color = color);
}

/// A glass card (Glass theme): the soft sheen, a 1 px bright edge and, in light, a soft green
/// shadow. A card given its own [color] (a tinted panel) keeps that colour, with the same edge.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.radius = 24, this.color, this.shadow = true});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;
  final bool shadow;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: color == null
        ? glassDecoration(radius: radius, shadow: shadow)
        : BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [BoxShadow(color: AppColors.glassEdge.withValues(alpha: AppColors.dark ? 0.6 : 0.9), spreadRadius: 1)],
          ),
    child: Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// The top of a tab, as in My Wallet: the official logo in a soft green tile and a bold title.
class TabHeader extends StatelessWidget {
  const TabHeader(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: AppColors.green.withValues(alpha: AppColors.dark ? 0.22 : 0.14), borderRadius: BorderRadius.circular(14)),
          child: SvgPicture.asset('assets/images/logo.svg'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: heading(26)),
              if (subtitle != null) Text(subtitle!, style: body(13, color: AppColors.muted)),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A rounded tile with an icon, for item kinds and sections.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, required this.color, required this.background, this.size = 44});
  final IconData icon;
  final Color color, background;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.32)),
    child: Icon(icon, color: color, size: size * 0.52),
  );
}

/// A small coloured label ("2 PDF", "Fits, but tight").
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.color, required this.background, this.icon});
  final String text;
  final Color color, background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(9)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(text, style: body(12, color: color, weight: FontWeight.w800)),
      ],
    ),
  );
}

/// A round button with an icon (back, share…).
class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.icon, required this.onPressed, required this.tooltip, this.color});
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? AppColors.card,
    shape: const CircleBorder(),
    child: IconButton(icon: Icon(icon, size: 22), tooltip: tooltip, onPressed: onPressed, constraints: const BoxConstraints.tightFor(width: 46, height: 46)),
  );
}

/// The friendly empty / error / loading states, each with Nestiy.
class NestiyMessage extends StatelessWidget {
  const NestiyMessage({super.key, required this.pose, required this.title, this.text, this.action, this.onAction});
  final NestiyPose pose;
  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Nestiy(pose, size: 160),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: heading(20)),
          if (text != null) ...[const SizedBox(height: 8), Text(text!, textAlign: TextAlign.center, style: body(15, color: AppColors.muted, weight: FontWeight.w700))],
          if (action != null) ...[const SizedBox(height: 18), SizedBox(width: 220, child: FilledButton(onPressed: onAction, child: Text(action!)))],
        ],
      ),
    ),
  );
}

void showMessage(String message, {bool error = false, String? action, VoidCallback? onAction}) {
  final ctx = Get.context;
  if (ctx == null) return;
  ScaffoldMessenger.of(ctx)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: body(14, color: error ? Colors.white : AppColors.bg)),
        backgroundColor: error ? AppColors.danger : AppColors.ink,
        duration: action != null ? const Duration(seconds: 8) : const Duration(seconds: 4),
        action: action != null && onAction != null ? SnackBarAction(label: action, textColor: AppColors.accent, onPressed: onAction) : null,
      ),
    );
}

Future<bool> confirmDialog(String title, String message, {String confirm = 'Delete', bool danger = true}) async {
  final ok = await Get.dialog<bool>(
    barrierColor: kDialogBarrier,
    AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Get.back(result: true),
          style: TextButton.styleFrom(foregroundColor: danger ? AppColors.danger : AppColors.accent),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<String?> textInputDialog(String title, {String initial = '', String label = 'Name', String action = 'Save', int maxLength = 120, int maxLines = 1, String? hint}) {
  final ctrl = TextEditingController(text: initial);
  return Get.dialog<String>(
    barrierColor: kDialogBarrier,
    AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: maxLength,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, hintText: hint),
        onSubmitted: maxLines == 1 ? (v) => Get.back(result: v.trim()) : null,
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        TextButton(onPressed: () => Get.back(result: ctrl.text.trim()), child: Text(action)),
      ],
    ),
  );
}

/// Shows Nestiy thinking while [task] runs.
Future<T> busy<T>(Future<T> Function() task, {String label = 'Please wait…'}) async {
  Get.dialog(
    barrierColor: kDialogBarrier,
    barrierDismissible: false,
    PopScope(
      canPop: false,
      child: Center(
        child: Material(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Nestiy(NestiyPose.thinking, size: 110),
                Text(label, style: heading(16)),
                const SizedBox(height: 12),
                const SizedBox(width: 120, child: LinearProgressIndicator(minHeight: 5, borderRadius: BorderRadius.all(Radius.circular(4)))),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    if (Get.isDialogOpen == true) Get.back();
  }
}
