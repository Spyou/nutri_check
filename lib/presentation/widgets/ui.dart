import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// The app's few building blocks. Screens are made from these.

final _whole = NumberFormat.decimalPattern('en');

/// 2310 as "2,310".
String fmt(num n) => _whole.format(n.round());

/// 1.5 as "1.5", 2.0 as "2".
String fmt1(num n) {
  final r = (n * 10).round() / 10;
  return r == r.roundToDouble() ? fmt(r) : r.toStringAsFixed(1);
}

extension Look on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  Color get fill => colors.surfaceContainerHighest;

  /// The picked choice inside a filled bar.
  Color get raised => Theme.of(this).brightness == Brightness.light
      ? colors.surface
      : Color.lerp(fill, colors.onSurface, .13)!;

  /// Room at the end of a tab, so its last row can scroll above the bar.
  double get tabBottom => MediaQuery.paddingOf(this).bottom + 12;
  Color get muted => colors.onSurfaceVariant;
}

const proteinColor = Color(0xFFD8492C);
const carbsColor = Color(0xFFDD9E12);
const fatColor = Color(0xFF4B79C8);

/// A page opened from another one: back button, centred title, content, and
/// optionally one action that always stays visible.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    this.title,
    required this.children,
    this.footer,
    this.close = false,
  });

  final String? title;
  final List<Widget> children;
  final Widget? footer;
  final bool close;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: footer == null ? null : Footer(child: footer!),
      body: SafeArea(
        bottom: footer == null,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  RoundButton(
                    close ? Icons.close_rounded : Icons.arrow_back_rounded,
                    label: close ? 'Close' : 'Back',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      title ?? '',
                      textAlign: TextAlign.center,
                      style: context.text.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Holds a page's main action. Used as a bottomNavigationBar, so messages
/// appear above it, and moved up by hand to stay clear of the keyboard.
class Footer extends StatelessWidget {
  const Footer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: child,
      ),
    ),
  );
}

class RoundButton extends StatelessWidget {
  const RoundButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onTap,
    this.color,
    this.background,
    this.size = 44,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Color? background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      label: label,
      child: Opacity(
        opacity: onTap == null ? .35 : 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: background ?? context.fill,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: size * .5,
            color: color ?? context.colors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Shrinks slightly while pressed.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down ? .94 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

enum ButtonKind { main, quiet, danger }

class BigButton extends StatelessWidget {
  const BigButton(
    this.label, {
    super.key,
    required this.onTap,
    this.kind = ButtonKind.main,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final ButtonKind kind;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (back, front) = switch (kind) {
      ButtonKind.main => (c.primary, c.onPrimary),
      ButtonKind.quiet => (context.fill, c.onSurface),
      ButtonKind.danger => (const Color(0xFFB3301A), Colors.white),
    };
    return Pressable(
      onTap: busy ? null : onTap,
      child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: back,
            borderRadius: BorderRadius.circular(28),
          ),
          child: busy
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: front,
                  ),
                )
              : Text(
                  label,
                  style: context.text.titleLarge?.copyWith(
                    fontSize: 17,
                    color: front,
                  ),
                ),
        ),
      ),
    );
  }
}

/// A list row with a hairline under it.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.line = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool line;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: line
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: context.colors.outlineVariant),
                ),
              )
            : null,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleMedium,
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: context.text.bodySmall),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );
  }
}

/// A row that opens another page.
class LinkRow extends StatelessWidget {
  const LinkRow(this.title, this.subtitle, {super.key, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListRow(
    title: title,
    subtitle: subtitle,
    onTap: onTap,
    trailing: Icon(Icons.chevron_right_rounded, color: context.muted),
  );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow(
    this.title,
    this.subtitle, {
    super.key,
    required this.value,
    required this.onChanged,
    this.extra,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => ListRow(
    title: title,
    subtitle: subtitle,
    trailing: Row(
      children: [
        if (extra != null) ...[extra!, const SizedBox(width: 12)],
        Semantics(
          label: title,
          child: Switch.adaptive(
            value: value,
            onChanged: onChanged,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? context.colors.primary
                  : context.muted.withValues(alpha: .45),
            ),
          ),
        ),
      ],
    ),
  );
}

class ValueRow extends StatelessWidget {
  const ValueRow(this.name, this.value, {super.key});

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.colors.outlineVariant)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: context.text.bodyMedium?.copyWith(color: context.muted),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: context.text.titleMedium,
          ),
        ),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.titleLarge)),
          ?trailing,
        ],
      ),
    ),
  );
}

/// A few choices, one picked.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> options;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.fill,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          for (final o in options.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: o.key == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(o.key);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: o.key == value
                          ? context.raised
                          : context.raised.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        o.value,
                        style: context.text.labelMedium?.copyWith(
                          color: o.key == value
                              ? context.colors.onSurface
                              : context.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

InputDecoration fieldLook(BuildContext context, {String? hint, Widget? icon}) {
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(20),
    borderSide: BorderSide(color: c, width: 2),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: context.text.bodyLarge?.copyWith(color: context.muted),
    prefixIcon: icon,
    filled: true,
    fillColor: context.fill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    border: border(Colors.transparent),
    enabledBorder: border(Colors.transparent),
    focusedBorder: border(context.colors.primary),
    errorBorder: border(context.colors.error),
    focusedErrorBorder: border(context.colors.error),
  );
}

/// A labelled text field. Give [number] for numeric input.
class Field extends StatelessWidget {
  const Field(
    this.label, {
    super.key,
    required this.controller,
    this.number = false,
    this.hint,
    this.maxLength,
    this.error,
    this.obscure = false,
    this.keyboard,
    this.autofill,
    this.onChanged,
    this.onDone,
  });

  final String label;
  final TextEditingController controller;
  final bool number;
  final String? hint;
  final int? maxLength;
  final String? error;
  final bool obscure;
  final TextInputType? keyboard;
  final String? autofill;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: context.text.bodySmall)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            obscureText: obscure,
            autocorrect: !obscure && keyboard != TextInputType.emailAddress,
            autofillHints: autofill == null ? null : [autofill!],
            keyboardType: number
                ? const TextInputType.numberWithOptions(decimal: true)
                : keyboard,
            inputFormatters: [
              if (number) FilteringTextInputFormatter.allow(RegExp('[0-9.]')),
              if (maxLength != null)
                LengthLimitingTextInputFormatter(maxLength),
            ],
            textInputAction: onDone == null
                ? TextInputAction.next
                : TextInputAction.done,
            onSubmitted: onDone == null ? null : (_) => onDone!(),
            onChanged: onChanged,
            style: context.text.bodyLarge,
            decoration: fieldLook(
              context,
              hint: hint,
            ).copyWith(errorText: error, errorMaxLines: 2),
          ),
        ),
      ],
    ),
  );
}

/// Food photo, or a plain icon when there is none.
class FoodImage extends StatelessWidget {
  const FoodImage(this.source, {super.key, this.icon});

  final String? source;
  final IconData? icon;

  static bool has(String? source) => (source ?? '').isNotEmpty;

  /// The picture at any size. [source] is a web address or a file here.
  static Widget picture(String source, {required Widget fallback}) {
    if (source.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: source,
        fit: BoxFit.cover,
        memCacheWidth: 900,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      );
    }
    return Image.file(
      File(source),
      fit: BoxFit.cover,
      cacheWidth: 900,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    final plain = IconTile(icon ?? Icons.restaurant_rounded);
    if (!has(source)) return plain;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox.square(
        dimension: 56,
        child: picture(source!, fallback: plain),
      ),
    );
  }
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color, this.background});

  final IconData icon;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: background ?? context.fill,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Icon(icon, color: color ?? context.muted),
  );
}

/// The person's photo, or their initial.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.name,
    required this.photo,
    this.size = 44,
    this.strong = false,
  });

  final String name;
  final String photo;
  final double size;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = Container(
      color: strong ? c.primary : context.fill,
      alignment: Alignment.center,
      child: Text(
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(),
        style: context.text.titleMedium?.copyWith(
          fontSize: size * .38,
          color: strong ? c.onPrimary : c.onSurface,
        ),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photo.isEmpty
            ? initial
            : FoodImage.picture(photo, fallback: initial),
      ),
    );
  }
}

/// Protein, carbs and fat side by side, with bars when goals are given.
class Macros extends StatelessWidget {
  const Macros({
    super.key,
    required this.proteins,
    required this.carbs,
    required this.fat,
    this.goals,
  });

  final double proteins;
  final double carbs;
  final double fat;
  final (double, double, double)? goals;

  @override
  Widget build(BuildContext context) {
    Widget one(String name, double value, double? goal, Color color) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: context.text.bodySmall),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    text: fmt(value),
                    style: context.text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    children: [
                      TextSpan(
                        text: goal == null ? ' g' : ' / ${fmt(goal)} g',
                        style: goal == null ? null : context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (goal != null) ...[
                const SizedBox(height: 8),
                SlimBar(goal <= 0 ? 0 : value / goal, color: color),
              ],
            ],
          ),
        );
    return Row(
      children: [
        one('Protein', proteins, goals?.$1, proteinColor),
        const SizedBox(width: 18),
        one('Carbs', carbs, goals?.$2, carbsColor),
        const SizedBox(width: 18),
        one('Fat', fat, goals?.$3, fatColor),
      ],
    );
  }
}

class SlimBar extends StatelessWidget {
  const SlimBar(this.part, {super.key, required this.color});

  final double part;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: Container(
      height: 4,
      color: context.fill,
      alignment: Alignment.centerLeft,
      child: AnimatedFractionallySizedBox(
        duration: motion(context, 600),
        curve: Curves.easeOutCubic,
        widthFactor: part.clamp(0, 1).toDouble(),
        heightFactor: 1,
        child: ColoredBox(color: color),
      ),
    ),
  );
}

/// Animation length, or none when the phone asks for less motion.
Duration motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// The leaf from the app icon.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'NutriCore',
    child: CustomPaint(
      size: Size.square(size),
      painter: _Leaf(
        context.colors.primary,
        context.colors.onSurface,
        context.colors.surface,
      ),
    ),
  );
}

class _Leaf extends CustomPainter {
  const _Leaf(this.leaf, this.tick, this.page);

  final Color leaf;
  final Color tick;
  final Color page;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    canvas.drawPath(
      Path()
        ..moveTo(14, 40)
        ..cubicTo(9, 20, 26, 9, 50, 8)
        ..relativeCubicTo(3, 20, -1, 36, -14, 41)
        ..relativeCubicTo(-9, 3, -18, -1, -22, -9)
        ..close(),
      Paint()..color = leaf,
    );
    final mark = Path()
      ..moveTo(8, 42)
      ..relativeCubicTo(8, -8, 14, 6, 20, 11)
      ..cubicTo(34, 48, 46, 36, 58, 26)
      ..cubicTo(48, 40, 38, 52, 30, 60)
      ..relativeCubicTo(-3, 2, -5, 1, -7, -2)
      ..relativeCubicTo(-4, -6, -8, -13, -15, -16)
      ..close();
    canvas
      ..drawPath(mark, Paint()..color = tick)
      ..drawPath(
        mark,
        Paint()
          ..color = page
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Leaf old) =>
      old.leaf != leaf || old.tick != tick || old.page != page;
}
