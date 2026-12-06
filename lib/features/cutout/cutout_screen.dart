import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/cutout_strings.dart';
import '../creation/created_library.dart';
import '../creation/rig_atlas.dart';
import '../creation/rig_draft.dart';
import '../creation/rig_editor.dart';
import 'background_removal.dart';
import 'cutout_preview.dart';

enum _Operation { importing, removing, exporting }

enum _Notice {
  dropOne,
  importFailed,
  removalFailed,
  exportFailed,
  saveFailed,
  exported,
}

class CutoutScreen extends StatefulWidget {
  const CutoutScreen({super.key, required this.isFigure});

  final bool isFigure;

  @override
  State<CutoutScreen> createState() => _CutoutScreenState();
}

class _CutoutScreenState extends State<CutoutScreen> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _dragging = false;
  bool _isBackdrop = true;
  int _step = 0;
  RigDraft? _draft;
  Uint8List? _original;
  Uint8List? _result;
  String? _filename;
  _Operation? _busy;
  _Notice? _notice;

  CutoutStrings get _labels => CutoutStrings(Localizations.localeOf(context));

  Future<void> _run(
    _Operation operation,
    _Notice failure,
    Future<void> Function() action,
  ) async {
    if (_busy != null) return;
    setState(() {
      _busy = operation;
      _notice = null;
    });
    try {
      await action();
    } catch (error) {
      debugPrint('${operation.name}: $error');
      if (mounted) setState(() => _notice = failure);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _import([
    XFile? dropped,
  ]) => _run(_Operation.importing, _Notice.importFailed, () async {
    final file =
        dropped ??
        await openFile(
          acceptedTypeGroups: [
            XTypeGroup(
              label: _labels.photos,
              extensions: const ['jpg', 'jpeg', 'png'],
              mimeTypes: const ['image/jpeg', 'image/png'],
            ),
          ],
        );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    final isJpeg =
        bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff;
    final isPng =
        bytes.length >= 8 &&
        ByteData.sublistView(bytes).getUint64(0) == 0x89504e470d0a1a0a;
    if (!isJpeg && !isPng) throw const FormatException('Expected JPEG or PNG');
    final codec = await ui.instantiateImageCodec(bytes);
    late Uint8List png;
    late RigDraft draft;
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('Cannot decode image');
        png = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        draft = RigDraft(image.width, image.height);
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
    if (!mounted) return;
    if (_draft?.pieces.isNotEmpty == true) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_labels.replaceQuestion),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_labels.back),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_labels.replace),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    setState(() {
      _original = png;
      _draft = draft;
      _filename = file.name;
      _name.text = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      _result = null;
    });
  });

  Future<void> _remove() =>
      _run(_Operation.removing, _Notice.removalFailed, () async {
        final result = await removeBackground(_original!);
        if (mounted) setState(() => _result = result);
      });

  Future<void> _export() =>
      _run(_Operation.exporting, _Notice.exportFailed, () async {
        final basename = _filename!.replaceFirst(RegExp(r'\.[^.]+$'), '');
        final name = '$basename-cutout.png';
        final location = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: const [
            XTypeGroup(
              label: 'PNG',
              extensions: ['png'],
              mimeTypes: ['image/png'],
            ),
          ],
        );
        if (location == null || !mounted) return;
        final destination = File(location.path);
        // Some native save dialogs do not confirm before replacing a file.
        await destination.create(exclusive: true);
        try {
          await destination.writeAsBytes(_result!, flush: true);
        } catch (_) {
          await destination.delete();
          rethrow;
        }
        if (mounted) setState(() => _notice = _Notice.exported);
      });

  Future<void> _save() =>
      _run(_Operation.exporting, _Notice.saveFailed, () async {
        final bytes = _result ?? _original!;
        final draft = _draft!;
        final name = _name.text.trim();
        if (widget.isFigure) {
          final (atlas, definition) = await renderRigAtlas(bytes, draft);
          final item = await saveRiggedFigure(
            name: name,
            png: atlas,
            definition: definition,
          );
          if (mounted) Navigator.of(context).pop(item);
        } else {
          final item = await saveCreatedItem(
            name: name,
            png: bytes,
            width: draft.width,
            height: draft.height,
            isFigure: false,
            fullScreenScenery: _isBackdrop,
          );
          if (mounted) Navigator.of(context).pop(item);
        }
      });

  String? get _status => switch (_notice) {
    _Notice.dropOne => _labels.dropOne,
    _Notice.saveFailed => _labels.saveFailed,
    _Notice.importFailed => _labels.importFailed,
    _Notice.removalFailed => _labels.removalFailed,
    _Notice.exportFailed => _labels.exportFailed,
    _Notice.exported => _labels.exported,
    null => switch (_busy) {
      _Operation.importing => _labels.importing,
      _Operation.removing => _labels.removing,
      _Operation.exporting => _labels.exporting,
      null => null,
    },
  };

  void _go(int index) => setState(() {
    _step = index;
    _notice = null;
  });

  @override
  Widget build(BuildContext context) {
    final labels = _labels;
    final steps = [
      labels.importImage,
      labels.removeBackground,
      if (widget.isFigure) ...[labels.cutPieces, labels.addJoints],
    ];
    final busy = _busy != null;
    final last = _step == steps.length - 1;
    final ready =
        !busy &&
        _original != null &&
        _name.text.trim().isNotEmpty &&
        (_step < 2 ||
            (_step == 2 ? _draft!.pieces.isNotEmpty : _draft!.connected));
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    labels.titleFor(widget.isFigure),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < steps.length; i++)
                        Semantics(
                          selected: i == _step,
                          child: Text(
                            '${i + 1}. ${steps[i]}',
                            style: TextStyle(
                              fontWeight: i == _step
                                  ? FontWeight.w800
                                  : FontWeight.normal,
                              color: i == _step
                                  ? colors.onSurface
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: IndexedStack(
                index: _step,
                sizing: StackFit.expand,
                children: [
                  _importPage(labels, busy),
                  _backgroundPage(labels, busy),
                  if (widget.isFigure)
                    for (final joints in [false, true])
                      if (_draft != null)
                        RigEditor(
                          key: ValueKey((_draft, joints)),
                          draft: _draft!,
                          image: _result ?? _original!,
                          joints: joints,
                          onChanged: () => setState(() {}),
                        )
                      else
                        const SizedBox.shrink(),
                ],
              ),
            ),
            if (_status case final status?)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 4,
                ),
                child: Semantics(liveRegion: true, child: Text(status)),
              ),
            if (busy) const LinearProgressIndicator(),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            if (_step == 0) {
                              Navigator.maybePop(context);
                            } else {
                              _go(_step - 1);
                            }
                          },
                    child: Text(labels.back),
                  ),
                  FilledButton(
                    onPressed: !ready
                        ? null
                        : last
                        ? _save
                        : () => _go(_step + 1),
                    child: Text(last ? labels.addToLibrary : labels.next),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _importPage(CutoutStrings labels, bool busy) => DropTarget(
    enable: !busy && _step == 0,
    onDragEntered: (_) => setState(() => _dragging = true),
    onDragExited: (_) => setState(() => _dragging = false),
    onDragDone: (drop) {
      setState(() => _dragging = false);
      if (drop.files.length == 1 && drop.files.single is DropItemFile) {
        _import(drop.files.single);
      } else {
        setState(() => _notice = _Notice.dropOne);
      }
    },
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: _dragging
            ? Border.all(color: Theme.of(context).colorScheme.primary, width: 3)
            : null,
      ),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            labels.importImage,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(labels.creatorHint),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: busy ? null : _import,
              child: Text(labels.openPhoto),
            ),
          ),
          if (_original != null) ...[
            TextField(
              controller: _name,
              enabled: !busy,
              decoration: InputDecoration(labelText: labels.libraryName),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
          ],
          CutoutPreview(
            title: labels.original,
            bytes: _original,
            height: 245,
            hint: labels.originalHint,
          ),
        ],
      ),
    ),
  );

  Widget _backgroundPage(CutoutStrings labels, bool busy) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 740;
      final original = CutoutPreview(
        title: labels.original,
        bytes: _original,
        height: wide ? 280 : 190,
        hint: labels.originalHint,
      );
      final cutout = CutoutPreview(
        title: labels.cutout,
        bytes: _result,
        height: wide ? 280 : 190,
        hint: labels.cutoutHint,
        transparent: true,
      );
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            labels.removeBackground,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(labels.backgroundHint),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (_result == null)
                OutlinedButton(
                  onPressed: busy ? null : _remove,
                  child: Text(labels.removeBackground),
                )
              else ...[
                OutlinedButton(
                  onPressed: busy ? null : () => setState(() => _result = null),
                  child: Text(labels.useOriginal),
                ),
                OutlinedButton(
                  onPressed: busy ? null : _export,
                  child: Text(labels.savePng),
                ),
              ],
              if (!widget.isFigure)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: true, label: Text(labels.backdrop)),
                    ButtonSegment(value: false, label: Text(labels.prop)),
                  ],
                  selected: {_isBackdrop},
                  onSelectionChanged: busy
                      ? null
                      : (v) => setState(() => _isBackdrop = v.single),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (wide)
            Row(
              children: [
                Expanded(child: original),
                const SizedBox(width: 16),
                Expanded(child: cutout),
              ],
            )
          else ...[
            original,
            const SizedBox(height: 12),
            cutout,
          ],
        ],
      );
    },
  );
}
