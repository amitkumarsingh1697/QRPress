import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import '../services/file_io.dart';
import '../services/qr_payload_service.dart';
import '../services/saas_store.dart';
import '../services/template_service.dart';
import '../theme/app_theme.dart';
import '../widgets/design_widgets.dart';
import '../widgets/print_options_sheet.dart';
import '../widgets/qr_preview_widget.dart';
import '../widgets/rich_color_picker.dart';
import '../widgets/upgrade_dialog.dart';

const _foregroundPresets = <(String, Color)>[
  ('Black', Color(0xFF000000)),
  ('Navy', Color(0xFF0B2C4A)),
  ('Forest', Color(0xFF14532D)),
  ('Maroon', Color(0xFF7F1D1D)),
  ('Purple', Color(0xFF4C1D95)),
  ('Teal dark', Color(0xFF134E4A)),
];

const _backgroundPresets = <(String, Color)>[
  ('White', Color(0xFFFFFFFF)),
  ('Cream', Color(0xFFFFF8E7)),
  ('Mist blue', Color(0xFFE8F0FE)),
  ('Pale grey', Color(0xFFF3F4F6)),
  ('Mint', Color(0xFFE6F4EA)),
  ('Blush', Color(0xFFFCE8E9)),
];

/// Screen 1: pick a content type, fill the form, style the code, export or
/// print it.
class CreateQrScreen extends StatefulWidget {
  const CreateQrScreen({
    super.key,
    required this.onSaveEntry,
    this.reloadNotifier,
  });

  /// Persists a history entry (owned by [HomeScreen]).
  final Future<void> Function(QrEntry entry) onSaveEntry;

  /// Set by the History tab to re-open an entry in this form.
  final ValueNotifier<QrEntry?>? reloadNotifier;

  @override
  State<CreateQrScreen> createState() => _CreateQrScreenState();
}

class _CreateQrScreenState extends State<CreateQrScreen> {
  QrContentType _type = QrContentType.url;
  QrErrorLevel _errorLevel = QrErrorLevel.m;
  Color _fg = const Color(0xFF000000);
  Color _bg = const Color(0xFFFFFFFF);
  int _exportSize = 1024;
  bool _wifiHidden = false;
  List<Color> _recentFg = [];
  List<Color> _recentBg = [];

  Uint8List? _logoBytes;
  String? _logoPath;

  final _outerKey = GlobalKey();
  final _innerKey = GlobalKey();

  // Form controllers.
  final _textCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _ssidCtrl = TextEditingController();
  final _wifiPassCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _orgCtrl = TextEditingController();
  final _contactPhoneCtrl = TextEditingController();
  final _contactEmailCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _smsPhoneCtrl = TextEditingController();
  final _smsMsgCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.reloadNotifier?.addListener(_onReloadRequested);
    _loadRecents();
  }

  Future<void> _loadRecents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<Color> decode(String key) {
        final raw = prefs.getString(key);
        if (raw == null) return [];
        return (jsonDecode(raw) as List)
            .map((v) => Color(v as int))
            .toList();
      }

      if (!mounted) return;
      setState(() {
        _recentFg = decode('recent_fg_colors');
        _recentBg = decode('recent_bg_colors');
      });
    } catch (_) {
      // Recent colours are a convenience only.
    }
  }

  Future<void> _pushRecent(bool foreground, Color color) async {
    final list = foreground ? _recentFg : _recentBg;
    list.removeWhere((c) => c.toARGB32() == color.toARGB32());
    list.insert(0, color);
    if (list.length > 10) list.removeRange(10, list.length);
    if (mounted) setState(() {});
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        foreground ? 'recent_fg_colors' : 'recent_bg_colors',
        jsonEncode(list.map((c) => c.toARGB32()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _openColorPicker({required bool foreground}) async {
    final picked = await showRichColorPicker(
      context,
      title: foreground ? 'QR colour' : 'Background colour',
      initialColor: foreground ? _fg : _bg,
      contrastAgainst: foreground ? _bg : _fg,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (foreground) {
        _fg = picked;
      } else {
        _bg = picked;
      }
    });
    await _pushRecent(foreground, picked);
  }

  void _onReloadRequested() {
    final entry = widget.reloadNotifier?.value;
    if (entry != null) _applyEntry(entry);
  }

  @override
  void dispose() {
    widget.reloadNotifier?.removeListener(_onReloadRequested);
    for (final c in [
      _textCtrl, _urlCtrl, _ssidCtrl, _wifiPassCtrl, _nameCtrl, _orgCtrl,
      _contactPhoneCtrl, _contactEmailCtrl, _websiteCtrl, _phoneCtrl,
      _smsPhoneCtrl, _smsMsgCtrl, _emailCtrl, _subjectCtrl, _bodyCtrl,
      _captionCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------- form helpers

  Map<String, String> _fields() {
    switch (_type) {
      case QrContentType.text:
        return {'text': _textCtrl.text};
      case QrContentType.url:
        return {'url': _urlCtrl.text};
      case QrContentType.wifi:
        return {
          'ssid': _ssidCtrl.text,
          'password': _wifiPassCtrl.text,
          'hidden': '$_wifiHidden',
        };
      case QrContentType.contact:
        return {
          'name': _nameCtrl.text,
          'org': _orgCtrl.text,
          'phone': _contactPhoneCtrl.text,
          'email': _contactEmailCtrl.text,
          'website': _websiteCtrl.text,
        };
      case QrContentType.phone:
        return {'phone': _phoneCtrl.text};
      case QrContentType.sms:
        return {'phone': _smsPhoneCtrl.text, 'message': _smsMsgCtrl.text};
      case QrContentType.email:
        return {
          'email': _emailCtrl.text,
          'subject': _subjectCtrl.text,
          'body': _bodyCtrl.text,
        };
    }
  }

  String get _payload => QrPayloadService.buildPayload(_type, _fields());

  void _applyEntry(QrEntry entry) {
    final f = entry.fields;
    void set(TextEditingController c, String key) =>
        c.text = f[key] ?? (key == 'text' ? entry.payload : '');

    setState(() {
      _type = entry.type;
      _fg = Color(entry.foregroundColor);
      _bg = Color(entry.backgroundColor);
      _errorLevel = entry.errorLevel;
      _wifiHidden = f['hidden'] == 'true';
      _captionCtrl.text = entry.caption;
      set(_textCtrl, 'text');
      set(_urlCtrl, 'url');
      set(_ssidCtrl, 'ssid');
      _wifiPassCtrl.text = f['password'] ?? '';
      set(_nameCtrl, 'name');
      set(_orgCtrl, 'org');
      set(_contactPhoneCtrl, 'phone');
      set(_contactEmailCtrl, 'email');
      set(_websiteCtrl, 'website');
      set(_phoneCtrl, 'phone');
      set(_smsPhoneCtrl, 'phone');
      set(_smsMsgCtrl, 'message');
      set(_emailCtrl, 'email');
      set(_subjectCtrl, 'subject');
      set(_bodyCtrl, 'body');
      _logoPath = entry.logoPath;
      _logoBytes = readFileBytes(entry.logoPath);
    });
  }

  bool _validateOrWarn() {
    final error = QrPayloadService.validate(_type, _fields());
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return false;
    }
    return true;
  }

  Future<Uint8List?> _capture(GlobalKey key) async {
    final boundary = key.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null || boundary.debugNeedsPaint) return null;
    final width = boundary.size.width;
    final pixelRatio =
        width <= 0 ? 3.0 : (_exportSize / width).clamp(1.0, 8.0);
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  void _setField(String key, String value) {
    switch (key) {
      case 'text':
        _textCtrl.text = value;
      case 'url':
        _urlCtrl.text = value;
      case 'ssid':
        _ssidCtrl.text = value;
      case 'password':
        _wifiPassCtrl.text = value;
      case 'hidden':
        _wifiHidden = value == 'true';
      case 'name':
        _nameCtrl.text = value;
      case 'org':
        _orgCtrl.text = value;
      case 'phone':
        // Phone/SMS/contact share most controllers; set all phone-ish ones
        // so switching type keeps the number visible.
        _contactPhoneCtrl.text = value;
        _phoneCtrl.text = value;
        _smsPhoneCtrl.text = value;
      case 'email':
        _contactEmailCtrl.text = value;
        _emailCtrl.text = value;
      case 'website':
        _websiteCtrl.text = value;
      case 'message':
        _smsMsgCtrl.text = value;
      case 'subject':
        _subjectCtrl.text = value;
      case 'body':
        _bodyCtrl.text = value;
    }
  }

  Future<void> _applyTemplate(QrTemplate template) async {
    final store = SaaSStore.instance;
    if (template.requiredTier.index > store.activePlan.index) {
      await showUpgradeDialog(context,
          feature: '${template.name} template');
      return;
    }
    setState(() {
      _type = template.contentType;
      _fg = template.foregroundColor;
      _bg = template.backgroundColor;
      _errorLevel = template.errorLevel;
      _captionCtrl.text = template.caption;
      template.fields.forEach(_setField);
    });
    store.recordEvent(
      AnalyticsEventType.templateApplied,
      metadata: {'template': template.id},
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '${template.name} applied — replace the sample values.')),
      );
    }
  }

  /// Saves to workspace history + records usage. Returns false when the
  /// workspace hit its monthly creation limit (upgrade dialog shown).
  Future<bool> _saveToHistory() async {
    final store = SaaSStore.instance;
    if (!store.canCreateMore()) {
      await showUpgradeDialog(
        context,
        feature: 'More QR codes',
        detail: 'The ${store.activeWorkspace.name} workspace ('
            '${store.activePlan.label} plan) reached its limit of '
            '${store.activeLimits.monthlyCreations} QR codes this month.',
      );
      return false;
    }
    final entry = QrEntry(
      id: QrEntry.newId(),
      type: _type,
      payload: _payload,
      fields: _fields(),
      caption: _captionCtrl.text.trim(),
      foregroundColor: _fg.toARGB32(),
      backgroundColor: _bg.toARGB32(),
      errorLevel: _errorLevel,
      createdAt: DateTime.now(),
      logoPath: _logoPath,
      workspaceId: store.activeWorkspace.id,
    );
    await widget.onSaveEntry(entry);
    store.recordEvent(
      AnalyticsEventType.qrCreated,
      metadata: {'type': _type.name, 'caption': entry.caption},
    );
    return true;
  }

  Future<void> _pickLogo() async {
    final store = SaaSStore.instance;
    if (!store.activeLimits.logoEmbedding) {
      await showUpgradeDialog(context, feature: 'Logo embedding');
      return;
    }
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    // Persist a copy in app documents so history entries keep working.
    final savedPath = await saveLogoCopy(bytes);
    if (!mounted) return;
    setState(() {
      _logoBytes = bytes;
      _logoPath = savedPath;
      // A centre logo covers modules: use the strongest correction.
      _errorLevel = QrErrorLevel.h;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Logo added — error correction set to H (30%).')),
    );
  }

  Future<void> _onPrint() async {
    if (!_validateOrWarn()) return;
    final systemBytes = await _capture(_innerKey);
    final thermalBytes = await _capture(_outerKey);
    if (systemBytes == null || thermalBytes == null || !mounted) return;
    if (!await _saveToHistory()) return;
    if (!mounted) return;
    await showPrintOptions(
      context: context,
      systemPngBytes: systemBytes,
      thermalPngBytes: thermalBytes,
      caption: _captionCtrl.text.trim(),
      payload: _payload,
    );
  }

  Future<void> _onSavePng() async {
    if (!_validateOrWarn()) return;
    final bytes = await _capture(_outerKey);
    if (bytes == null || !mounted) return;
    if (!await _saveToHistory()) return;

    final savedToGallery = await saveToGallery(
      bytes,
      'qr_${DateTime.now().millisecondsSinceEpoch}',
    );
    String message;
    if (savedToGallery) {
      message = 'Saved to your photo gallery.';
    } else {
      final path = await writeTempPng(bytes);
      message = path != null
          ? 'QR image saved to: $path'
          : 'QR image ready — use Share to save it.';
    }
    if (!mounted) return;
    SaaSStore.instance.recordEvent(AnalyticsEventType.pngSaved);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  Future<void> _onShare() async {
    if (!_validateOrWarn()) return;
    final bytes = await _capture(_outerKey);
    if (bytes == null) return;
    if (!await _saveToHistory()) return;
    final path = await writeTempPng(bytes);
    final xFile = path != null
        ? XFile(path, mimeType: 'image/png')
        : XFile.fromData(bytes, name: 'qr.png', mimeType: 'image/png');
    await Share.shareXFiles(
      [xFile],
      subject: _captionCtrl.text.trim().isEmpty
          ? 'QR code'
          : _captionCtrl.text.trim(),
    );
    SaaSStore.instance.recordEvent(AnalyticsEventType.qrShared);
  }

  void _clearForm() {
    setState(() {
      for (final c in [
        _textCtrl, _urlCtrl, _ssidCtrl, _wifiPassCtrl, _nameCtrl, _orgCtrl,
        _contactPhoneCtrl, _contactEmailCtrl, _websiteCtrl, _phoneCtrl,
        _smsPhoneCtrl, _smsMsgCtrl, _emailCtrl, _subjectCtrl, _bodyCtrl,
        _captionCtrl,
      ]) {
        c.clear();
      }
      _logoBytes = null;
      _logoPath = null;
      _wifiHidden = false;
    });
  }

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final payload = _payload;
    final goodContrast = hasGoodContrast(_fg, _bg);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._templateStrip(),
          const SizedBox(height: 18),
          const Text('What should the QR code contain?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in QrContentType.values)
                ChoiceChip(
                  avatar: Icon(t.icon, size: 16),
                  label: Text(t.label),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ..._buildFields(context),
          const SizedBox(height: 12),
          TextField(
            controller: _captionCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Caption (shown under the QR code)',
              hintText: 'e.g. Scan me · Gate 2',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.label_outline),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: FloatAnimation(
              child: TiltCard(
                child: PremiumCard(
                  gradientBorder: true,
                  padding: EdgeInsets.zero,
                  child: QrPreviewCard(
                outerKey: _outerKey,
                innerKey: _innerKey,
                payload: payload,
                foregroundColor: _fg,
                backgroundColor: _bg,
                errorLevel: _errorLevel,
                caption: _captionCtrl.text,
                qrSize: 260,
                logoImage:
                    _logoBytes == null ? null : MemoryImage(_logoBytes!),
                  ),
                ),
              ),
            ),
          ),
          if (payload.isNotEmpty && !goodContrast) ...[
            const SizedBox(height: 8),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.warning_amber, size: 16, color: Colors.orange),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Low contrast — this code may be hard to scan.',
                    style: TextStyle(color: Colors.orange),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          ExpansionTile(
            title: const Text('Customise'),
            subtitle: const Text('Colours, logo, error correction, size'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              if (SaaSStore.instance.activeLimits.brandProfile) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final brand = SaaSStore.instance.activeBrand;
                      setState(() {
                        _fg = Color(brand.foregroundColor);
                        _bg = Color(brand.backgroundColor);
                      });
                    },
                    icon: const Icon(Icons.palette_outlined, size: 18),
                    label: Text(
                        'Apply brand colours (${SaaSStore.instance.activeWorkspace.name})'),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              _colorField(
                label: 'QR colour',
                current: _fg,
                presets: _foregroundPresets,
                recents: _recentFg,
                onPick: (c) => setState(() => _fg = c),
                onOpenPicker: () => _openColorPicker(foreground: true),
              ),
              const SizedBox(height: 18),
              _colorField(
                label: 'Background',
                current: _bg,
                presets: _backgroundPresets,
                recents: _recentBg,
                onPick: (c) => setState(() => _bg = c),
                onOpenPicker: () => _openColorPicker(foreground: false),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<QrErrorLevel>(
                      initialValue: _errorLevel,
                      decoration: const InputDecoration(
                        labelText: 'Error correction',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final e in QrErrorLevel.values)
                          DropdownMenuItem(value: e, child: Text(e.label)),
                      ],
                      onChanged: (v) =>
                          setState(() => _errorLevel = v ?? QrErrorLevel.m),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _exportSize,
                      decoration: const InputDecoration(
                        labelText: 'Image size',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 512, child: Text('512 px')),
                        DropdownMenuItem(value: 1024, child: Text('1024 px')),
                        DropdownMenuItem(
                            value: 2048, child: Text('2048 px (print)')),
                      ],
                      onChanged: (v) => setState(() => _exportSize = v ?? 1024),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (_logoBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(_logoBytes!,
                          width: 44, height: 44, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Logo embedded in centre')),
                    IconButton(
                      tooltip: 'Remove logo',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() {
                        _logoBytes = null;
                        _logoPath = null;
                      }),
                    ),
                  ] else ...[
                    OutlinedButton.icon(
                      onPressed: _pickLogo,
                      icon: Icon(SaaSStore.instance.activeLimits.logoEmbedding
                          ? Icons.image
                          : Icons.lock_outline),
                      label: Text(SaaSStore.instance.activeLimits.logoEmbedding
                          ? 'Add centre logo'
                          : 'Centre logo (Pro)'),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'A logo covers part of the code, so higher error '
                        'correction is applied automatically.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Print QR code',
            icon: Icons.print,
            onPressed: _onPrint,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _onSavePng,
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Save PNG'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _onShare,
                  icon: const Icon(Icons.share),
                  label: const Text('Share'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: payload.isEmpty
                      ? null
                      : () async {
                          await _saveToHistory();
                        },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Save'),
                ),
              ),
            ],
          ),
          TextButton.icon(
            onPressed: _clearForm,
            icon: const Icon(Icons.clear),
            label: const Text('Clear form'),
          ),
        ],
      ),
    );
  }

  /// Colour field: live preview tile (tap → rich picker), quick presets,
  /// a rainbow "Custom" tile, and recently used custom colours.
  Widget _colorField({
    required String label,
    required Color current,
    required List<(String, Color)> presets,
    required List<Color> recents,
    required ValueChanged<Color> onPick,
    required VoidCallback onOpenPicker,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final hex =
        '#${current.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

    Widget circle(Color color, double size, bool selected, VoidCallback tap,
            {String? tooltip}) {
      return Tooltip(
        message: tooltip ?? '',
        child: GestureDetector(
          onTap: tap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? scheme.primary : scheme.outline,
                width: selected ? 3 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: selected
                ? Icon(Icons.check,
                    size: size * 0.5,
                    color: color.computeLuminance() > 0.5
                        ? Colors.black
                        : Colors.white)
                : null,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(
              hex,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Current-colour preview — tap to open the rich picker.
            Tooltip(
              message: 'Open colour picker',
              child: GestureDetector(
                onTap: onOpenPicker,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: current,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: scheme.outline.withValues(alpha: 0.7)),
                    boxShadow: [
                      BoxShadow(
                        color: current.withValues(alpha: 0.40),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.color_lens_outlined,
                    size: 22,
                    color: current.computeLuminance() > 0.5
                        ? Colors.black54
                        : Colors.white70,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final (name, color) in presets)
                    circle(color, 34, current == color, () => onPick(color),
                        tooltip: name),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Rainbow custom-colour tile.
            Tooltip(
              message: 'Custom colour',
              child: GestureDetector(
                onTap: onOpenPicker,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const SweepGradient(
                          colors: [
                            Color(0xFFFF6A5C),
                            Color(0xFFFFB020),
                            Color(0xFF2EC4A6),
                            Color(0xFF2F80ED),
                            Color(0xFF6C4CF1),
                            Color(0xFFFF6A5C),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.iris.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.palette,
                          color: Colors.white, size: 24),
                    ),
                    const SizedBox(height: 5),
                    const Text('Custom',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (recents.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text('Recent',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final color in recents)
                      circle(color, 27, current == color, () => onPick(color),
                          tooltip: '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Retail-first template picker shown above the content-type chips.
  List<Widget> _templateStrip() {
    final plan = SaaSStore.instance.activePlan;
    return [
      const Row(
        children: [
          Icon(Icons.dashboard_customize_outlined, size: 18),
          SizedBox(width: 8),
          Text('Start from a template',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ],
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: TemplateService.templates.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final t = TemplateService.templates[index];
            final locked = t.requiredTier.index > plan.index;
            return SizedBox(
              width: 168,
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _applyTemplate(t),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(t.icon,
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary),
                            const Spacer(),
                            if (locked)
                              const Icon(Icons.lock_outline, size: 16)
                            else if (t.isPremium)
                              const Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text('PRO',
                                    style: TextStyle(fontSize: 10)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(t.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Text(
                          t.description,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _buildFields(BuildContext context) {
    Widget field(
      TextEditingController c, {
      required String label,
      String? hint,
      IconData? icon,
      TextInputType? keyboard,
      int maxLines = 1,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: keyboard,
          maxLines: maxLines,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            prefixIcon: icon == null ? null : Icon(icon),
            border: const OutlineInputBorder(),
          ),
        ),
      );
    }

    switch (_type) {
      case QrContentType.text:
        return [
          field(_textCtrl,
              label: 'Text', hint: 'Any text or message…', icon: Icons.text_fields, maxLines: 3),
        ];
      case QrContentType.url:
        return [
          field(_urlCtrl,
              label: 'Web address',
              hint: 'example.com/page',
              icon: Icons.link,
              keyboard: TextInputType.url),
        ];
      case QrContentType.wifi:
        return [
          field(_ssidCtrl,
              label: 'Network name (SSID)',
              hint: 'MyHomeWiFi',
              icon: Icons.wifi),
          field(_wifiPassCtrl,
              label: 'Password (leave empty for open networks)',
              icon: Icons.lock_outline,
              keyboard: TextInputType.visiblePassword),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hidden network'),
            value: _wifiHidden,
            onChanged: (v) => setState(() => _wifiHidden = v),
          ),
        ];
      case QrContentType.contact:
        return [
          field(_nameCtrl, label: 'Full name', icon: Icons.person),
          field(_orgCtrl, label: 'Organisation', icon: Icons.business),
          field(_contactPhoneCtrl,
              label: 'Phone', icon: Icons.phone, keyboard: TextInputType.phone),
          field(_contactEmailCtrl,
              label: 'Email', icon: Icons.email, keyboard: TextInputType.emailAddress),
          field(_websiteCtrl,
              label: 'Website', icon: Icons.language, keyboard: TextInputType.url),
        ];
      case QrContentType.phone:
        return [
          field(_phoneCtrl,
              label: 'Phone number',
              hint: '+91 98XXX XXXXX',
              icon: Icons.phone,
              keyboard: TextInputType.phone),
        ];
      case QrContentType.sms:
        return [
          field(_smsPhoneCtrl,
              label: 'Phone number',
              icon: Icons.phone,
              keyboard: TextInputType.phone),
          field(_smsMsgCtrl,
              label: 'Message (optional)',
              icon: Icons.sms,
              maxLines: 3),
        ];
      case QrContentType.email:
        return [
          field(_emailCtrl,
              label: 'Email address',
              icon: Icons.email,
              keyboard: TextInputType.emailAddress),
          field(_subjectCtrl, label: 'Subject (optional)'),
          field(_bodyCtrl,
              label: 'Message (optional)', maxLines: 3),
        ];
    }
  }
}
