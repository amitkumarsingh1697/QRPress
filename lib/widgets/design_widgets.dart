import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared premium UI kit: brand logo, mesh/textured backgrounds, layered
/// cards, gradient CTAs and 3D motion widgets (tilt, float, entrance).

// ---------------------------------------------------------------------- logo

/// QRPress logo mark (bundled raster asset), with a gradient fallback.
class QrPressLogo extends StatelessWidget {
  const QrPressLogo({super.key, this.size = 40, this.shadow = true});

  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/logo/qrpress_logo.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(Icons.qr_code_2, color: Colors.white, size: size * 0.62),
      ),
    );
    if (!shadow) return image;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppColors.iris.withValues(alpha: 0.38),
            blurRadius: size * 0.45,
            offset: Offset(0, size * 0.16),
          ),
        ],
      ),
      child: image,
    );
  }
}

/// Logo + wordmark row used in app bars / empty states.
class QrPressWordmark extends StatelessWidget {
  const QrPressWordmark({super.key, this.logoSize = 38, this.subtitle});

  final double logoSize;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        QrPressLogo(size: logoSize),
        const SizedBox(width: AppSpacing.md),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'QRPress',
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: logoSize * 0.52,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: scheme.onSurface,
                height: 1.0,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ surfaces

/// App-wide backdrop: soft iris/azure/coral gradient blobs over a subtle
/// dot-grid + fine-grain texture. Sits behind every tab.
class MeshBackground extends StatelessWidget {
  const MeshBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final blobAlpha = isDark ? 0.30 : 0.16;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        Positioned(
          right: -190,
          top: -170,
          child: _blob(
              440,
              RadialGradient(colors: [
                AppColors.iris.withValues(alpha: blobAlpha),
                AppColors.iris.withValues(alpha: 0),
              ])),
        ),
        Positioned(
          left: -210,
          bottom: -190,
          child: _blob(
              500,
              RadialGradient(colors: [
                AppColors.azure.withValues(alpha: blobAlpha * 0.9),
                AppColors.azure.withValues(alpha: 0),
              ])),
        ),
        Positioned(
          left: 90,
          top: 320,
          child: _blob(
              300,
              RadialGradient(colors: [
                AppColors.coral.withValues(alpha: blobAlpha * 0.45),
                AppColors.coral.withValues(alpha: 0),
              ])),
        ),
        CustomPaint(
          painter: _TexturePainter(
            color: scheme.onSurface.withValues(alpha: isDark ? 0.055 : 0.045),
          ),
        ),
        child,
      ],
    );
  }

  Widget _blob(double size, Gradient gradient) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
      );
}

/// Dot-grid + deterministic fine grain, drawn once per background.
class _TexturePainter extends CustomPainter {
  _TexturePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = color;
    const spacing = 26.0;
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.1, dot);
      }
    }
    // Fine grain (fixed seed → stable texture between frames).
    final rnd = math.Random(7);
    final grain = Paint()..color = color.withValues(alpha: color.a * 0.5);
    for (var i = 0; i < 420; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        0.7,
        grain,
      );
    }
  }

  @override
  bool shouldRepaint(_TexturePainter oldDelegate) => oldDelegate.color != color;
}

/// Card with layered depth shadows and optional gradient border.
class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.gradientBorder = false,
    this.radius = AppRadius.xl,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool gradientBorder;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final innerRadius = BorderRadius.circular(radius - (gradientBorder ? 1.2 : 0));
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.10),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Container(
        padding: EdgeInsets.all(gradientBorder ? 1.2 : 0),
        decoration: BoxDecoration(
          gradient: gradientBorder ? AppColors.primaryGradient : null,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: innerRadius,
            border: gradientBorder
                ? null
                : Border.all(color: scheme.outline.withValues(alpha: 0.5)),
          ),
          // 2px left inset: Sora's 'W' has a negative side bearing that
          // would otherwise clip against the card edge.
          child: Padding(
            padding: const EdgeInsets.only(left: 2),
            child: ClipRRect(borderRadius: innerRadius, child: child),
          ),
        ),
      ),
    );
  }
}

/// Small gradient tile behind an icon (dashboard stats, templates…).
class GradientIconTile extends StatelessWidget {
  const GradientIconTile({
    super.key,
    required this.icon,
    this.gradient = AppColors.primaryGradient,
    this.size = 44,
  });

  final IconData icon;
  final Gradient gradient;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: AppColors.iris.withValues(alpha: 0.30),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.52),
    );
  }
}

/// Eyebrow + title section header used across screens.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.trailing,
  });

  final String title;
  final String? eyebrow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(title, style: theme.textTheme.titleLarge),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- buttons

/// Primary CTA with iris gradient, glow shadow and press-scale feedback.
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.gradient = AppColors.primaryGradient,
    this.height = 54,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final double height;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(AppRadius.md),
              boxShadow: [
                BoxShadow(
                  color: AppColors.iris.withValues(alpha: 0.38),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Text(
                  widget.label,
                  style: const TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: -0.1,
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

// --------------------------------------------------------------------- motion

/// Gentle idle float (respects the OS reduced-motion setting).
class FloatAnimation extends StatefulWidget {
  const FloatAnimation({super.key, required this.child, this.amplitude = 5});

  final Widget child;
  final double amplitude;

  @override
  State<FloatAnimation> createState() => _FloatAnimationState();
}

class _FloatAnimationState extends State<FloatAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.of(context).disableAnimations) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Transform.translate(
          offset: Offset(0, (t - 0.5) * 2 * widget.amplitude),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 3D tilt: the card leans toward the pointer (hover on desktop, drag on
/// touch) with perspective, a moving sheen and spring-back on release.
class TiltCard extends StatefulWidget {
  const TiltCard({super.key, required this.child, this.maxTilt = 0.13});

  final Widget child;
  final double maxTilt;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  double _rx = 0;
  double _ry = 0;

  void _reset() => setState(() {
        _rx = 0;
        _ry = 0;
      });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return MouseRegion(
      onHover: reduceMotion
          ? null
          : (event) {
              final box = context.findRenderObject() as RenderBox?;
              if (box == null || !box.hasSize) return;
              final local = box.globalToLocal(event.position);
              final nx = ((local.dx / box.size.width) - 0.5) * 2;
              final ny = ((local.dy / box.size.height) - 0.5) * 2;
              setState(() {
                _ry = nx.clamp(-1.0, 1.0) * widget.maxTilt;
                _rx = -ny.clamp(-1.0, 1.0) * widget.maxTilt;
              });
            },
      onExit: reduceMotion ? null : (_) => _reset(),
      child: GestureDetector(
        onPanUpdate: reduceMotion
            ? null
            : (d) => setState(() {
                  _ry = (_ry + d.delta.dx * 0.0018)
                      .clamp(-widget.maxTilt, widget.maxTilt);
                  _rx = (_rx - d.delta.dy * 0.0018)
                      .clamp(-widget.maxTilt, widget.maxTilt);
                }),
        onPanEnd: (_) => _reset(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0016)
            ..rotateX(_rx)
            ..rotateY(_ry),
          transformAlignment: Alignment.center,
          child: Stack(
            children: [
              widget.child,
              // Moving sheen that follows the tilt.
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment(-1 + _ry * 6, -1 + _rx * 6),
                          end: Alignment(1, 1),
                          colors: [
                            Colors.white.withValues(alpha: 0.14),
                            Colors.white.withValues(alpha: 0),
                          ],
                          stops: const [0, 0.55],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Staggered fade + rise entrance for list/dashboard children.
class AnimatedEntrance extends StatefulWidget {
  const AnimatedEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.dy = 16,
  });

  final Widget child;
  final int index;
  final double dy;

  @override
  State<AnimatedEntrance> createState() => _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<AnimatedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final delay = Duration(
        milliseconds: (widget.index * 70).clamp(0, 420));
    _timer = Timer(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedBuilder(
      animation: CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      builder: (context, child) {
        final t = _controller.value;
        final curved = Curves.easeOutCubic.transform(t);
        return Opacity(
          opacity: curved.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - curved) * widget.dy),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
