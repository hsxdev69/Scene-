import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/scene_tokens.dart';

/// SCENE• wordmark with red full-stop and optional eyebrow tagline.
class SceneWordmark extends StatelessWidget {
  const SceneWordmark({
    super.key,
    this.title = 'PanFlix',
    this.tagline = 'REWIND • STREAM • REPEAT',
    this.fontSize = 30,
  });

  final String title;
  final String? tagline;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: p.ink,
              letterSpacing: -0.5,
              height: 1.0,
            ),
            children: [
              TextSpan(text: title),
              TextSpan(
                text: '•',
                style: TextStyle(color: p.cinemaRed),
              ),
            ],
          ),
        ),
        if (tagline != null) ...[
          const SizedBox(height: 4),
          Text(
            tagline!,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 2.0,
                  fontSize: 10,
                ),
          ),
        ],
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onSeeAll,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SceneDimens.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (onSeeAll != null)
                TextButton(
                  onPressed: onSeeAll,
                  child: Text(
                    'See All ›',
                    style: TextStyle(
                      color: p.cinemaRed,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final btn = icon != null
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 20),
            label: Text(label),
          )
        : FilledButton(
            onPressed: onPressed,
            child: Text(label),
          );
    return expanded ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class SceneOutlineButton extends StatelessWidget {
  const SceneOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final btn = icon != null
        ? OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
          )
        : OutlinedButton(
            onPressed: onPressed,
            child: Text(label),
          );
    return expanded ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class SceneChip extends StatelessWidget {
  const SceneChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? p.cinemaRed : p.paperRaised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? p.cinemaRed : p.hairline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : p.ink,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class SceneSearchBar extends StatelessWidget {
  const SceneSearchBar({
    super.key,
    required this.controller,
    this.hint = 'Search films, series, anime…',
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Container(
      decoration: BoxDecoration(
        color: p.paperRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.hairline),
        boxShadow: const [SceneDimens.warmShadow],
      ),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: TextStyle(color: p.ink, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: p.inkMuted, fontSize: 15),
          prefixIcon: Icon(Icons.search_rounded, color: p.inkMuted),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close_rounded, color: p.inkMuted, size: 20),
                  onPressed: onClear,
                )
              : null,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleColor,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: titleColor ?? p.ink,
                        ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            trailing ??
                Icon(Icons.chevron_right_rounded, color: p.inkMuted, size: 22),
          ],
        ),
      ),
    );
  }
}

class SceneEmptyState extends StatelessWidget {
  const SceneEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: p.paperRaised,
                shape: BoxShape.circle,
                border: Border.all(color: p.hairline),
              ),
              child: Icon(icon, color: p.cinemaRed, size: 28),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              SceneOutlineButton(
                label: actionLabel!,
                onPressed: onAction,
                expanded: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.radius = SceneDimens.radiusPoster,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (disableAnim) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: p.paperRaised,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: p.hairline.withValues(alpha: 0.6)),
        ),
      );
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _shimmer,
        builder: (context, _) {
          final t = _shimmer.value * 2 - 1; // -1..1
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(color: p.hairline.withValues(alpha: 0.6)),
              gradient: LinearGradient(
                begin: Alignment(t - 0.7, -0.2),
                end: Alignment(t + 0.7, 0.2),
                colors: [
                  p.paperRaised,
                  p.hairline.withValues(alpha: 0.55),
                  p.paperRaised,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// #1 TAB PILL GLIDE — Segmented pill control where front edge leads and back edge catches up.
class SceneSegmentedPillBar extends StatefulWidget {
  const SceneSegmentedPillBar({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.pillColor,
    this.backgroundColor,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Color? pillColor;
  final Color? backgroundColor;

  @override
  State<SceneSegmentedPillBar> createState() => _SceneSegmentedPillBarState();
}

class _SceneSegmentedPillBarState extends State<SceneSegmentedPillBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  double _fromIdx = 0;
  double _toIdx = 0;

  @override
  void initState() {
    super.initState();
    _fromIdx = widget.selectedIndex.toDouble();
    _toIdx = _fromIdx;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant SceneSegmentedPillBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      final currentT = _ctrl.isAnimating ? _ctrl.value : 1.0;
      _fromIdx = _fromIdx + (_toIdx - _fromIdx) * Curves.easeOutCubic.transform(currentT);
      _toIdx = widget.selectedIndex.toDouble();
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final count = widget.labels.length.clamp(1, 20);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final pillColor = widget.pillColor ?? p.cinemaRed;
    final bgColor = widget.backgroundColor ?? p.paperRaised;

    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.hairline),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotW = constraints.maxWidth / count;
          return RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = disableAnim ? 1.0 : _ctrl.value;
                final frontT = Curves.easeOutCubic.transform(t);
                final backT = const Interval(0.18, 1.0, curve: Curves.easeOut).transform(t);

                final movingRight = _toIdx >= _fromIdx;
                final leftIdx = movingRight
                    ? _fromIdx + (_toIdx - _fromIdx) * backT
                    : _fromIdx + (_toIdx - _fromIdx) * frontT;
                final rightIdx = movingRight
                    ? _fromIdx + (_toIdx - _fromIdx) * frontT
                    : _fromIdx + (_toIdx - _fromIdx) * backT;

                final pillLeft = (leftIdx * slotW).clamp(0.0, constraints.maxWidth - slotW);
                final pillRight = ((rightIdx + 1) * slotW).clamp(slotW, constraints.maxWidth);
                final pillWidth = (pillRight - pillLeft).clamp(slotW, slotW * 1.35);

                return Stack(
                  children: [
                    Positioned(
                      left: pillLeft,
                      top: 0,
                      bottom: 0,
                      width: pillWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: pillColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    Row(
                      children: List.generate(count, (i) {
                        final selected = i == widget.selectedIndex;
                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.onSelected(i),
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: disableAnim
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : p.ink,
                                ),
                                child: Text(
                                  widget.labels[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// #2 SKELETON HANDOFF — Staggered reveal (scale 0.98->1.0, opacity 0->1, 280ms, max 8 staggered).
class SceneSkeletonReveal extends StatefulWidget {
  const SceneSkeletonReveal({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  State<SceneSkeletonReveal> createState() => _SceneSkeletonRevealState();
}

class _SceneSkeletonRevealState extends State<SceneSkeletonReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    final delayMs = (widget.index.clamp(0, 8)) * 40;
    if (delayMs == 0) {
      _ctrl.forward();
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_ctrl.value);
          return Opacity(
            opacity: t,
            child: Transform.scale(
              scale: 0.98 + 0.02 * t,
              child: child,
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// #4 ORIGIN-AWARE MENU/SHEET — Grows out of the tapped button's corner (~220ms easeOutCubic).
Future<T?> showOriginSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  GlobalKey? originKey,
}) {
  final disableAnim = MediaQuery.disableAnimationsOf(context);
  Alignment origin = Alignment.bottomCenter;
  if (originKey?.currentContext != null) {
    final box = originKey!.currentContext!.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      final pos = box.localToGlobal(box.size.center(Offset.zero));
      final screen = MediaQuery.sizeOf(context);
      final ax = ((pos.dx / screen.width) * 2 - 1).clamp(-1.0, 1.0);
      final ay = ((pos.dy / screen.height) * 2 - 1).clamp(-1.0, 1.0);
      origin = Alignment(ax, ay);
    }
  }

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black54,
    transitionDuration: disableAnim ? Duration.zero : const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) => Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: ctx.scene.paperRaised,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
        clipBehavior: Clip.antiAlias,
        child: builder(ctx),
      ),
    ),
    transitionBuilder: (ctx, anim, _, child) {
      if (disableAnim) return child;
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.72, end: 1.0).animate(curved),
          alignment: origin,
          child: child,
        ),
      );
    },
  );
}

enum MorphButtonState { idle, loading, progress, done, error }

/// #5 BUTTON TO PROGRESS — Morphs button into an 8dp red progress bar and back.
class MorphingProgressButton extends StatelessWidget {
  const MorphingProgressButton({
    super.key,
    required this.state,
    required this.idleLabel,
    required this.onPressed,
    this.progress,
    this.icon = Icons.play_arrow_rounded,
  });

  final MorphButtonState state;
  final String idleLabel;
  final VoidCallback? onPressed;
  final double? progress;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final isBar = state == MorphButtonState.loading || state == MorphButtonState.progress;

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: disableAnim ? Duration.zero : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        height: isBar ? 26 : 48,
        alignment: Alignment.center,
        child: isBar
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state == MorphButtonState.progress && progress != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${(progress! * 100).round()}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.cinemaRed,
                        ),
                      ),
                    ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 8,
                      width: double.infinity,
                      child: LinearProgressIndicator(
                        value: state == MorphButtonState.progress ? progress : null,
                        backgroundColor: p.hairline,
                        valueColor: AlwaysStoppedAnimation<Color>(p.cinemaRed),
                      ),
                    ),
                  ),
                ],
              )
            : SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: onPressed,
                  icon: Icon(
                    state == MorphButtonState.done
                        ? Icons.check_rounded
                        : (state == MorphButtonState.error ? Icons.refresh_rounded : icon),
                    size: 20,
                  ),
                  label: Text(
                    state == MorphButtonState.done
                        ? 'Downloaded'
                        : (state == MorphButtonState.error ? 'Retry' : idleLabel),
                  ),
                ),
              ),
      ),
    );
  }
}

/// #6 LIQUID HEART — Sine-wave red fill rising/draining inside a heart path (~600ms).
class LiquidHeartButton extends StatefulWidget {
  const LiquidHeartButton({
    super.key,
    required this.isFavorite,
    required this.onToggle,
    this.size = 24,
  });

  final bool isFavorite;
  final VoidCallback onToggle;
  final double size;

  @override
  State<LiquidHeartButton> createState() => _LiquidHeartButtonState();
}

class _LiquidHeartButtonState extends State<LiquidHeartButton>
    with TickerProviderStateMixin {
  late final AnimationController _fillCtrl;
  late final AnimationController _popCtrl;

  @override
  void initState() {
    super.initState();
    _fillCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      value: widget.isFavorite ? 1.0 : 0.0,
    );
    _popCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  @override
  void didUpdateWidget(covariant LiquidHeartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFavorite != widget.isFavorite) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _fillCtrl.value = widget.isFavorite ? 1.0 : 0.0;
        return;
      }
      if (widget.isFavorite) {
        _fillCtrl.forward().then((_) {
          if (mounted) _popCtrl.forward(from: 0);
        });
      } else {
        _fillCtrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _fillCtrl.dispose();
    _popCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return GestureDetector(
      onTap: widget.onToggle,
      behavior: HitTestBehavior.opaque,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_fillCtrl, _popCtrl]),
          builder: (context, _) {
            final popT = _popCtrl.value;
            final scale = popT == 0
                ? 1.0
                : 1.0 + 0.15 * math.sin(popT * math.pi);
            return Transform.scale(
              scale: scale,
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: _LiquidHeartPainter(
                  fill: _fillCtrl.value,
                  red: p.cinemaRed,
                  stroke: p.inkMuted,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LiquidHeartPainter extends CustomPainter {
  _LiquidHeartPainter({
    required this.fill,
    required this.red,
    required this.stroke,
  });

  final double fill;
  final Color red;
  final Color stroke;

  Path _heartPath(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(w * 0.5, h * 0.88)
      ..cubicTo(w * 0.12, h * 0.62, w * 0.04, h * 0.34, w * 0.22, h * 0.18)
      ..cubicTo(w * 0.34, h * 0.07, w * 0.48, h * 0.14, w * 0.5, h * 0.24)
      ..cubicTo(w * 0.52, h * 0.14, w * 0.66, h * 0.07, w * 0.78, h * 0.18)
      ..cubicTo(w * 0.96, h * 0.34, w * 0.88, h * 0.62, w * 0.5, h * 0.88)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final heart = _heartPath(size);
    if (fill > 0) {
      canvas.save();
      canvas.clipPath(heart);
      final waterY = size.height * (1.05 - fill * 1.1);
      final sloshAmp = fill < 0.98 && fill > 0.02 ? 3.2 : 0.0;
      final wave = Path()..moveTo(0, size.height);
      wave.lineTo(0, waterY);
      for (double x = 0; x <= size.width; x += 2) {
        final y = waterY +
            math.sin((x / size.width) * math.pi * 2 + fill * math.pi * 4) *
                sloshAmp;
        wave.lineTo(x, y);
      }
      wave
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(wave, Paint()..color = red);
      canvas.restore();
    }
    canvas.drawPath(
      heart,
      Paint()
        ..color = fill > 0.5 ? red : stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(_LiquidHeartPainter old) =>
      old.fill != fill || old.red != red || old.stroke != stroke;
}

/// #7 HOLD TO CONFIRM — 900ms left-to-right pale red sweep with haptic tick on completion.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.showHint = true,
  });

  final String label;
  final VoidCallback onConfirmed;
  final bool showHint;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_completed) {
          _completed = true;
          HapticFeedback.mediumImpact();
          widget.onConfirmed();
        }
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _startHold() {
    _completed = false;
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.value = 1.0;
      HapticFeedback.mediumImpact();
      widget.onConfirmed();
      return;
    }
    _ctrl.forward(from: 0);
  }

  void _cancelHold() {
    if (!_completed && _ctrl.value > 0) {
      _ctrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTapDown: (_) => _startHold(),
          onTapUp: (_) => _cancelHold(),
          onTapCancel: _cancelHold,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: p.paper,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.cinemaRed.withValues(alpha: 0.45)),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _ctrl.value,
                            child: Container(
                              color: p.cinemaRed.withValues(alpha: 0.24),
                            ),
                          ),
                        ),
                        Text(
                          widget.label,
                          style: TextStyle(
                            color: p.cinemaRed,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (widget.showHint) ...[
          const SizedBox(height: 3),
          Text(
            'Press and hold to confirm',
            style: TextStyle(fontSize: 10, color: p.inkMuted),
          ),
        ],
      ],
    );
  }
}

/// #8 TOGGLE SQUASH — 260ms easeOutBack switch with 1.4x horizontal knob squash mid-slide.
class SceneSquashSwitch extends StatefulWidget {
  const SceneSquashSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<SceneSquashSwitch> createState() => _SceneSquashSwitchState();
}

class _SceneSquashSwitchState extends State<SceneSquashSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant SceneSquashSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _ctrl.value = widget.value ? 1.0 : 0.0;
      } else if (widget.value) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return GestureDetector(
      onTap: () => widget.onChanged(!widget.value),
      behavior: HitTestBehavior.opaque,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = Curves.easeOutBack.transform(_ctrl.value).clamp(0.0, 1.15);
            final stretch = 1.0 + 0.4 * math.sin(_ctrl.value * math.pi);
            final knobW = 22.0 * stretch;
            final trackColor = Color.lerp(p.hairline, p.cinemaRed, _ctrl.value)!;
            final left = (3.0 + t * (48.0 - 22.0 - 6.0)).clamp(3.0, 48.0 - knobW - 3.0);

            return Container(
              width: 48,
              height: 28,
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: left,
                    top: 3,
                    child: Container(
                      width: knobW,
                      height: 22,
                      decoration: BoxDecoration(
                        color: p.paperRaised,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: const [SceneDimens.warmShadow],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
