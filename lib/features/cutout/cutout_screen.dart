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
import 'photo_drop_card.dart';
import 'photo_cropper.dart';
import 'mask_editor.dart';

enum _Operation { importing, removing, exporting }

enum _Notice {
  dropOne,
  importFailed,
  removalFailed,
  modelUnavailable,
  runtimeUnavailable,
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
  bool _compareOriginal = false;
  int _step = 0;
  RigDraft? _draft;
  Uint8List? _source;
  Size _sourceSize = Size.zero;
  Rect _crop = Rect.zero;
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
      if (mounted) {
        setState(
          () => _notice = switch (error) {
            CutoutDependencyException(dependency: CutoutDependency.model) =>
              _Notice.modelUnavailable,
            CutoutDependencyException(dependency: CutoutDependency.runtime) =>
              _Notice.runtimeUnavailable,
            _ => failure,
          },
        );
      }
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
        ByteData.sublistView(bytes).getUint32(0) == 0x89504e47 &&
        ByteData.sublistView(bytes).getUint32(4) == 0x0d0a1a0a;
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
    if (!await _mayReplacePieces() || !mounted) return;
    setState(() {
      _source = _original = png;
      _sourceSize = Size(draft.width.toDouble(), draft.height.toDouble());
      _crop = Offset.zero & _sourceSize;
      _draft = draft;
      _filename = file.name;
      _name.text = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      _result = null;
    });
  });

  Future<bool> _mayReplacePieces() async {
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
      return mounted && replace == true;
    }
    return true;
  }

  Future<void> _openCrop() async {
    final source = _source!;
    final rect = await Navigator.push<Rect>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PhotoCropper(photo: source, size: _sourceSize, initial: _crop),
      ),
    );
    if (rect == null ||
        rect == _crop ||
        !mounted ||
        !await _mayReplacePieces() ||
        !mounted)
      return;
    await _run(_Operation.importing, _Notice.importFailed, () async {
      final bytes = rect == (Offset.zero & _sourceSize)
          ? source
          : await cropPhoto(source, rect);
      if (!mounted) return;
      setState(() {
        _crop = rect;
        _original = bytes;
        _result = null;
        _draft = RigDraft(rect.width.toInt(), rect.height.toInt());
      });
    });
  }

  Future<void> _remove() =>
      _run(_Operation.removing, _Notice.removalFailed, () async {
        final result = await removeBackground(_original!);
        if (mounted)
          setState(() {
            _result = result;
            _compareOriginal = false;
          });
      });

  Future<void> _cleanUp() async {
    final adjusted = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => MaskEditor(original: _original!, cutout: _result!),
      ),
    );
    if (adjusted != null && mounted) {
      setState(() {
        _result = adjusted;
        _compareOriginal = false;
      });
    }
  }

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
    _Notice.modelUnavailable => _labels.modelUnavailable,
    _Notice.runtimeUnavailable => _labels.runtimeUnavailable,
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
    final width = MediaQuery.sizeOf(context).width;
    final margin = ((width - 1060) / 2).clamp(16.0, double.infinity);
    final compact = width < 760;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: const Color(0xff232323),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: margin, vertical: 12),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      labels.titleFor(widget.isFigure),
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'DejaVu Serif',
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (var i = 0; i < steps.length; i++)
                          Semantics(
                            selected: i == _step,
                            label: compact && i != _step ? steps[i] : null,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: i == _step
                                    ? const Color(0xffebebeb)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                child: Text(
                                  compact && i != _step
                                      ? '${i + 1}'
                                      : '${i + 1}. ${steps[i]}',
                                  style: TextStyle(
                                    color: i == _step
                                        ? colors.onSurface
                                        : const Color(0xffd8d8d8),
                                    fontWeight: i == _step
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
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
              padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    onPressed: busy
                        ? null
                        : () {
                            if (_step == 0) {
                              Navigator.maybePop(context);
                            } else {
                              _go(_step - 1);
                            }
                          },
                    label: Text(labels.back),
                  ),
                  if (_original != null)
                    FilledButton.icon(
                      icon: Icon(
                        last
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 18,
                      ),
                      iconAlignment: IconAlignment.end,
                      onPressed: !ready
                          ? null
                          : last
                          ? _save
                          : () => _go(_step + 1),
                      label: Text(last ? labels.addToLibrary : labels.next),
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
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SizedBox(
              width: double.infinity,
              child: _original == null
                  ? PhotoDropCard(
                      figure: widget.isFigure,
                      dragging: _dragging,
                      onOpen: busy ? null : _import,
                      labels: labels,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CutoutPreview(
                          title: labels.original,
                          bytes: _original,
                          height: 215,
                          hint: labels.originalHint,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _name,
                          enabled: !busy,
                          decoration: InputDecoration(
                            labelText: labels.libraryName,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              onPressed: busy ? null : _openCrop,
                              icon: const Icon(Icons.crop),
                              label: Text(labels.crop),
                            ),
                            TextButton(
                              onPressed: busy ? null : _import,
                              child: Text(labels.replace),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _backgroundPage(CutoutStrings labels, bool busy) => LayoutBuilder(
    builder: (context, constraints) {
      final showCutout = _result != null && !_compareOriginal;
      return ListView(
        padding: EdgeInsets.symmetric(
          horizontal: ((constraints.maxWidth - 850) / 2).clamp(
            20.0,
            double.infinity,
          ),
          vertical: 20,
        ),
        children: [
          if (_result != null)
            Center(
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(labels.original)),
                  ButtonSegment(value: false, label: Text(labels.cutout)),
                ],
                selected: {_compareOriginal},
                onSelectionChanged: (v) =>
                    setState(() => _compareOriginal = v.single),
              ),
            ),
          const SizedBox(height: 8),
          CutoutPreview(
            title: showCutout ? labels.cutout : labels.original,
            bytes: showCutout ? _result : _original,
            height: (constraints.maxHeight * .55).clamp(150.0, 460.0),
            hint: labels.originalHint,
            transparent: showCutout,
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (_result == null)
                FilledButton.icon(
                  icon: const Icon(Icons.auto_fix_high_outlined),
                  onPressed: busy ? null : _remove,
                  label: Text(labels.removeBackground),
                )
              else ...[
                FilledButton.icon(
                  icon: const Icon(Icons.brush_outlined),
                  onPressed: busy ? null : _cleanUp,
                  label: Text(labels.cleanUp),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => setState(() => _result = null),
                  child: Text(labels.useOriginal),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.download_outlined),
                  onPressed: busy ? null : _export,
                  label: Text(labels.savePng),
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
        ],
      );
    },
  );
}
