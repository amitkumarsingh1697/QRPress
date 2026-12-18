import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'design_widgets.dart';

/// Rich colour picker sheet: saturation/value square + hue ring,
/// H/S/V and RGB sliders, hex input and a live contrast verdict
/// against the paired QR colour. Returns the picked (opaque) colour.
Future<Color?> showRichColorPicker(
  BuildContext context, {
  required String title,
  required Color initialColor,
  Color? contrastAgainst,
}) {
  return showModalBottomSheet<Color>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RichColorPickerSheet(
      title: title,
      initialColor: initialColor,
      contrastAgainst: contrastAgainst,
    ),
  );
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final ratio = (l1 + 0.05) / (l2 + 0.05);
  return ratio < 1 ? 1 / ratio : ratio;
}

String _hexOf(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

class _RichColorPickerSheet extends StatefulWidget {
  const _RichColorPickerSheet({
    required this.title,
    required this.initialColor,
    this.contrastAgainst,
  });

  final String title;
  final Color initialColor;
  final Color? contrastAgainst;

  @override
  State<_RichColorPickerSheet> createState() => _RichColorPickerSheetState();
}

class _RichColorPickerSheetState extends State<_RichColorPickerSheet> {
  late HSVColor _hsv;
  late final TextEditingController _hexCtrl;
  late final FocusNode _hexFocus;
  bool _editingHex = false;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
    _hexCtrl = TextEditingController(text: _hexOf(widget.initialColor));
    _hexFocus = FocusNode()
      ..addListener(() {
        setState(() => _editingHex = _hexFocus.hasFocus);
        if (!_hexFocus.hasFocus) {
          _hexCtrl.text = _hexOf(_hsv.toColor());
        }
      });
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    _hexFocus.dispose();
    super.dispose();
  }

  Color get _color => _hsv.toColor();

  void _setHsv(HSVColor next, {bool fromHex = false}) {
    setState(() => _hsv = next);
    if (!fromHex && !_editingHex) {
      _hexCtrl.text = _hexOf(next.toColor());
    }
  }

  void _applyHex(String raw) {
    var hex = raw.trim().replaceAll('#', '');
    if (hex.length == 3) {
      hex = hex.split('').map((c) => '$c$c').join();
    }
    if (hex.length != 6) return;
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return;
    _setHsv(
      HSVColor.fromColor(Color(0xFF000000 | value)),
      fromHex: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _color;
    final rgb = color;
    final r = (rgb.r * 255).round();
    final g = (rgb.g * 255).round();
    final b = (rgb.b * 255).round();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: widget.title, eyebrow: 'Custom colour'),
            // SV square + hue ring
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1.55,
                    child: _SvSquare(
                      hsv: _hsv,
                      onChanged: (s, v) =>
                          _setHsv(_hsv.withSaturation(s).withValue(v)),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                SizedBox(
                  width: 92,
                  height: 92,
                  child: _HueRing(
                    hue: _hsv.hue,
                    onChanged: (h) => _setHsv(_hsv.withHue(h)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _sliderRow(
              label: 'Hue',
              valueLabel: '${_hsv.hue.round()}°',
              value: _hsv.hue,
              min: 0,
              max: 360,
              divisions: 360,
              activeColor: HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
              onChanged: (v) => _setHsv(_hsv.withHue(v)),
            ),
            _sliderRow(
              label: 'Saturation',
              valueLabel: '${(_hsv.saturation * 100).round()}%',
              value: _hsv.saturation,
              min: 0,
              max: 1,
              divisions: 100,
              activeColor:
                  HSVColor.fromAHSV(1, _hsv.hue, 1, _hsv.value).toColor(),
              onChanged: (v) => _setHsv(_hsv.withSaturation(v)),
            ),
            _sliderRow(
              label: 'Brightness',
              valueLabel: '${(_hsv.value * 100).round()}%',
              value: _hsv.value,
              min: 0,
              max: 1,
              divisions: 100,
              activeColor: HSVColor.fromAHSV(1, _hsv.hue, _hsv.saturation, 1).toColor(),
              onChanged: (v) => _setHsv(_hsv.withValue(v)),
            ),
            const SizedBox(height: 4),
            _sliderRow(
              label: 'Red',
              valueLabel: '$r',
              value: r.toDouble(),
              min: 0,
              max: 255,
              divisions: 255,
              activeColor: Colors.redAccent,
              onChanged: (v) => _setRgb(v.round(), g, b),
            ),
            _sliderRow(
              label: 'Green',
              valueLabel: '$g',
              value: g.toDouble(),
              min: 0,
              max: 255,
              divisions: 255,
              activeColor: Colors.green,
              onChanged: (v) => _setRgb(r, v.round(), b),
            ),
            _sliderRow(
              label: 'Blue',
              valueLabel: '$b',
              value: b.toDouble(),
              min: 0,
              max: 255,
              divisions: 255,
              activeColor: Colors.blueAccent,
              onChanged: (v) => _setRgb(r, g, v.round()),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                // Live preview chip
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: scheme.outline.withValues(alpha: 0.6)),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: TextField(
                    controller: _hexCtrl,
                    focusNode: _hexFocus,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: _applyHex,
                    decoration: const InputDecoration(
                      labelText: 'Hex',
                      prefixText: '# ',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.contrastAgainst != null) ...[
              const SizedBox(height: 14),
              _contrastVerdict(widget.contrastAgainst!),
            ],
            const SizedBox(height: 18),
            GradientButton(
              label: 'Use this colour',
              icon: Icons.check,
              onPressed: () => Navigator.of(context).pop(color),
            ),
          ],
        ),
      ),
    );
  }

  void _setRgb(int r, int g, int b) {
    _setHsv(HSVColor.fromColor(Color(0xFF000000 | (r << 16) | (g << 8) | b)));
  }

  Widget _contrastVerdict(Color against) {
    final ratio = _contrastRatio(_color, against);
    final (icon, label, tint) = ratio >= 3.0
        ? (Icons.check_circle, 'Good contrast — will scan reliably', AppColors.mint)
        : ratio >= 2.0
            ? (Icons.warning_amber,
                'Fair contrast — test-scan after printing', AppColors.amber)
            : (Icons.error_outline,
                'Poor contrast — this may not scan', const Color(0xFFD92D20));
    return Row(
      children: [
        Icon(icon, size: 18, color: tint),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label,
              style: TextStyle(color: tint, fontWeight: FontWeight.w600)),
        ),
        Text('${ratio.toStringAsFixed(1)}:1',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _sliderRow({
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required Color activeColor,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(label, style: const TextStyle(fontSize: 13)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            activeColor: activeColor,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(valueLabel,
              textAlign: TextAlign.end,
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- hue ring UI

class _HueRing extends StatelessWidget {
  const _HueRing({required this.hue, required this.onChanged});

  final double hue;
  final ValueChanged<double> onChanged;

  void _pick(Offset local, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    var deg = math.atan2(dy, dx) * 180 / math.pi + 90;
    if (deg < 0) deg += 360;
    onChanged(deg.clamp(0.0, 360.0));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition, size),
          onPanUpdate: (d) => _pick(d.localPosition, size),
          child: CustomPaint(
            size: size,
            painter: _HueRingPainter(hue),
          ),
        );
      },
    );
  }
}

class _HueRingPainter extends CustomPainter {
  _HueRingPainter(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 11;
    const ringWidth = 17.0;
    for (var deg = 0; deg < 360; deg += 2) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..color = HSVColor.fromAHSV(1, deg.toDouble(), 1, 1).toColor();
      final start = (deg - 90) * math.pi / 180;
      const sweep = 2.6 * math.pi / 180;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        paint,
      );
    }
    // Thumb
    final rad = (hue - 90) * math.pi / 180;
    final thumbCenter =
        center + Offset(math.cos(rad) * radius, math.sin(rad) * radius);
    final thumbColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    canvas.drawCircle(thumbCenter, 11, Paint()..color = Colors.white);
    canvas.drawCircle(thumbCenter, 8, Paint()..color = thumbColor);
  }

  @override
  bool shouldRepaint(_HueRingPainter old) => old.hue != hue;
}

// ------------------------------------------------------------ SV square UI

class _SvSquare extends StatelessWidget {
  const _SvSquare({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final void Function(double saturation, double value) onChanged;

  void _pick(Offset local, Size size) {
    // Thumb is inset by 11px so it never clips at the edges.
    final s = ((local.dx - 11) / (size.width - 22)).clamp(0.0, 1.0);
    final v = (1 - (local.dy - 11) / (size.height - 22)).clamp(0.0, 1.0);
    onChanged(s, v);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _pick(d.localPosition, size),
          onPanUpdate: (d) => _pick(d.localPosition, size),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CustomPaint(
              size: size,
              painter: _SvPainter(hsv),
              child: const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);

  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final base = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    // Horizontal: white (saturation 0) → pure hue (saturation 1)
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, base],
        ).createShader(rect),
    );
    // Vertical: transparent (value 1) → black (value 0)
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
    // Thumb (inset so it never clips at the square's edges)
    final thumb = Offset(
      11 + hsv.saturation * (size.width - 22),
      11 + (1 - hsv.value) * (size.height - 22),
    );
    canvas.drawCircle(thumb, 11, Paint()..color = Colors.white);
    canvas.drawCircle(thumb, 8, Paint()..color = hsv.toColor());
  }

  @override
  bool shouldRepaint(_SvPainter old) =>
      old.hsv.hue != hsv.hue ||
      old.hsv.saturation != hsv.saturation ||
      old.hsv.value != hsv.value;
}
