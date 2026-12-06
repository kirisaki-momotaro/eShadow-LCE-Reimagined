import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import '../creation/create_library_item.dart';
import '../library/catalog.dart';
import '../library/library_gallery.dart';
import '../recording/recording_dot.dart';
import '../recording/stage_recorder.dart';
import '../recording/video_project.dart';
import '../stage/presentation_window.dart';
import '../stage/scenery_inspector.dart';
import '../stage/stage_toolbar.dart';
import '../stage/stage_layers.dart';
import '../stage/stage_view.dart';
import '../video_editor/video_editor_screen.dart';
import 'studio_header.dart';

enum _SceneryAction { pin, edit }

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.onLanguageChanged});

  final ValueChanged<Locale> onLanguageChanged;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final _stage = StageController();
  final _recorder = StageRecorder();
  final _stageFocus = FocusNode();
  final _created = <String, CatalogItem>{};
  late Future<Catalog> _catalog;
  var _page = StudioPage.figures;
  var _createdFailed = false;
  var _presenting = false;
  var _recordingBusy = false;
  Timer? _savedNotice;
  var _editingScenery = false;
  Future<VideoProject>? _project;

  @override
  void initState() {
    super.initState();
    _recorder.addListener(_recordingChanged);
    _catalog = Catalog.load();
    _loadCreations();
  }

  @override
  void dispose() {
    _savedNotice?.cancel();
    _recorder.removeListener(_recordingChanged);
    _recorder.dispose();
    _stageFocus.dispose();
    _stage.dispose();
    _project?.then<void>(
      (project) => project.dispose(),
      onError: (Object _) {},
    );
    super.dispose();
  }

  Future<void> _loadCreations() async {
    try {
      final items = await loadCreatedItems();
      if (!mounted) return;
      setState(() {
        for (final item in items) {
          _created.putIfAbsent(item.id, () => item);
        }
        _createdFailed = false;
      });
    } on MissingPluginException {
      // The application support directory is unavailable without a host runner.
    } catch (error) {
      debugPrint('Could not load creations: $error');
      if (mounted) setState(() => _createdFailed = true);
    }
  }

  void _toggle(CatalogItem item) {
    setState(() {
      if (_stage.items.contains(item)) {
        _stage.removeItem(item);
      } else if (item.isFigure) {
        _stage.addFigure(item);
      } else if (item.fullScreenScenery) {
        _stage.setBackdrop(item);
      } else {
        _stage.addProp(item);
      }
    });
  }

  Future<void> _create({required bool isFigure}) async {
    final item = await createLibraryItem(context, isFigure: isFigure);
    if (!mounted || item == null) return;
    _created[item.id] = item;
    _toggle(item);
  }

  Future<void> _clearStage(StudioStrings labels) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(labels.clearStageQuestion),
        content: Text(labels.clearStageHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(labels.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(labels.clearStage),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _editingScenery = false;
        _stage.clear();
      });
    }
  }

  void _recordingChanged() => setState(() {});

  Future<void> _recordingAction(
    Future<void> Function() action,
    String failureMessage,
  ) async {
    if (_recordingBusy) return;
    setState(() => _recordingBusy = true);
    try {
      await action();
    } catch (error) {
      debugPrint('Recording operation failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureMessage)));
      }
    } finally {
      if (mounted) setState(() => _recordingBusy = false);
    }
  }

  Future<VideoProject> _openProject() => _project ??= VideoProject.open();

  Future<void> _appendRecording(StudioStrings labels) =>
      _recordingAction(() async {
        final take = await _recorder.stop();
        if (take == null || !mounted) return;
        final VideoProject project;
        try {
          project = await _openProject();
        } catch (_) {
          _project = null;
          rethrow;
        }
        await project.append(take);
        await _recorder.discard();
        if (mounted && !_presenting) {
          _savedNotice?.cancel();
          setState(() {
            _savedNotice = Timer(const Duration(seconds: 2), () {
              if (mounted) setState(() => _savedNotice = null);
            });
          });
        }
      }, labels.recordingSaveFailed);

  Future<void> _discardRecording(StudioStrings labels) =>
      _recordingAction(() async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(labels.discardRecordingQuestion),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(labels.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(labels.discardRecording),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) await _recorder.discard();
      }, labels.recordingFailed);

  Widget _recordingControl(StudioStrings labels) {
    final style = FilledButton.styleFrom(
      shape: const StadiumBorder(),
      backgroundColor: const Color(0xffe5e5e5),
      foregroundColor: Theme.of(context).colorScheme.primary,
      disabledBackgroundColor: const Color(0xff5c5c5c),
      disabledForegroundColor: const Color(0xffe7e7e7),
    );
    final busy = _recordingBusy || _recorder.isSaving;
    if (_recorder.isRecording) {
      return FilledButton.icon(
        style: style,
        onPressed: busy ? null : () => _appendRecording(labels),
        icon: const RecordingDot(recording: true),
        label: Text(labels.stopRecording),
      );
    }
    if (_recorder.hasUnsavedRecording) {
      return FilledButton(
        style: style,
        onPressed: busy ? null : () => _appendRecording(labels),
        child: Text(labels.saveRecording),
      );
    }
    return FilledButton.icon(
      style: style,
      icon: const RecordingDot(recording: false),
      onPressed: busy
          ? null
          : () => _recordingAction(() async {
              _savedNotice?.cancel();
              _savedNotice = null;
              await _recorder.start();
            }, labels.recordingFailed),
      label: Text(labels.startRecording),
    );
  }

  Future<void> _setPresentation(bool enabled) async {
    if (_presenting == enabled) return;
    setState(() {
      _presenting = enabled;
      _editingScenery = false;
    });
    if (enabled) _stageFocus.requestFocus();
    try {
      await setPresentationFullscreen(enabled);
    } catch (error) {
      debugPrint('Could not change window presentation mode: $error');
    }
  }

  void _editScenery() {
    setState(() => _editingScenery = true);
    _stageFocus.requestFocus();
  }

  void _closeScenery() {
    if (_editingScenery) setState(() => _editingScenery = false);
  }

  Future<void> _sceneryMenu(Offset global) async {
    if (_presenting || !_stage.hasSelectedScenery) return;
    final labels = StudioStrings(Localizations.localeOf(context));
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final position = overlay.globalToLocal(global);
    final action = await showMenu<_SceneryAction>(
      context: context,
      position: RelativeRect.fromSize(position & Size.zero, overlay.size),
      items: [
        PopupMenuItem(
          value: _SceneryAction.pin,
          child: Text(_stage.selectedSceneryPinned ? labels.unpin : labels.pin),
        ),
        PopupMenuItem(
          value: _SceneryAction.edit,
          child: Text(labels.editScenery),
        ),
      ],
    );
    if (!mounted || !_stage.hasSelectedScenery || _page != StudioPage.stage)
      return;
    switch (action) {
      case _SceneryAction.pin:
        _stage.toggleSelectedSceneryPin();
      case _SceneryAction.edit:
        _editScenery();
      case null:
        break;
    }
  }

  void _openPage(StudioPage page) => setState(() {
    _page = page;
    _editingScenery = false;
  });

  Widget _videoEditor(StudioStrings labels) => FutureBuilder(
    future: _openProject(),
    builder: (context, snapshot) {
      if (snapshot.data case final project?) {
        return VideoEditorScreen(
          project: project,
          onBackToStage: () => _openPage(StudioPage.stage),
        );
      }
      return Center(
        child: snapshot.hasError
            ? _LibraryNotice(
                message: labels.videoProjectFailed,
                retryLabel: labels.tryAgain,
                onRetry: () => setState(() => _project = null),
              )
            : CircularProgressIndicator(semanticsLabel: labels.videoEditor),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final labels = StudioStrings(Localizations.localeOf(context));
    final colors = Theme.of(context).colorScheme;
    final isFigure = _page == StudioPage.figures;
    final selected = _stage.items.toSet();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (!_presenting)
              StudioHeader(
                current: _page,
                labels: labels,
                lockedToStage: _recorder.isRecording || _recordingBusy,
                onPageChanged: _openPage,
                onLanguageChanged: widget.onLanguageChanged,
              ),
            if (_page == StudioPage.stage && !_presenting && _editingScenery)
              CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape):
                      _closeScenery,
                },
                child: SceneryInspector(
                  controller: _stage,
                  onClose: _closeScenery,
                  onSelectionChanged: _stageFocus.requestFocus,
                ),
              ),
            Expanded(
              key: const ValueKey('studio-view'),
              child: _page == StudioPage.stage
                  ? CallbackShortcuts(
                      bindings: {
                        if (_presenting)
                          const SingleActivator(
                            LogicalKeyboardKey.escape,
                          ): () =>
                              _setPresentation(false)
                        else if (_editingScenery)
                          const SingleActivator(LogicalKeyboardKey.escape):
                              _closeScenery,
                      },
                      child: Focus(
                        focusNode: _stageFocus,
                        child: ColoredBox(
                          color: colors.primary,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_editingScenery)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _closeScenery,
                                ),
                              Padding(
                                key: const ValueKey('stage-artwork'),
                                padding: _presenting
                                    ? EdgeInsets.zero
                                    : const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: StageView(
                                  controller: _stage,
                                  recorder: _recorder,
                                  onSceneryMenu: _presenting
                                      ? null
                                      : _sceneryMenu,
                                  onSceneryFocusChanged: (sceneryHit) {
                                    if (!sceneryHit) _closeScenery();
                                  },
                                ),
                              ),
                              if (_presenting)
                                Positioned(
                                  top: 12,
                                  left: 12,
                                  right: 12,
                                  child: Wrap(
                                    alignment: WrapAlignment.end,
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (_recorder.isRecording)
                                        _PresentationButton(
                                          onPressed: _recordingBusy
                                              ? null
                                              : () => _appendRecording(labels),
                                          label: labels.stopRecording,
                                          recording: true,
                                        ),
                                      _PresentationButton(
                                        onPressed: () =>
                                            _setPresentation(false),
                                        label: labels.exitFullScreen,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : _page == StudioPage.videoEditor
                  ? _videoEditor(labels)
                  : FutureBuilder(
                      future: _catalog,
                      builder: (context, snapshot) {
                        final catalog = snapshot.data;
                        final status = snapshot.hasError
                            ? _LibraryNotice(
                                message: labels.catalogFailed,
                                retryLabel: labels.tryAgain,
                                onRetry: () =>
                                    setState(() => _catalog = Catalog.load()),
                              )
                            : _createdFailed
                            ? _LibraryNotice(
                                message: labels.customItemsFailed,
                                retryLabel: labels.tryAgain,
                                onRetry: _loadCreations,
                              )
                            : snapshot.connectionState ==
                                  ConnectionState.waiting
                            ? Semantics(
                                liveRegion: true,
                                child: Text(labels.loading),
                              )
                            : null;
                        return LibraryGallery(
                          items: [
                            ..._created.values.where(
                              (item) => item.isFigure == isFigure,
                            ),
                            ...?(isFigure
                                ? catalog?.figures
                                : catalog?.sceneries),
                          ],
                          isFigure: isFigure,
                          selected: selected,
                          onToggle: _toggle,
                          onCreate: () => _create(isFigure: isFigure),
                          status: status,
                        );
                      },
                    ),
            ),
            if (_page == StudioPage.stage && !_presenting)
              StageToolbar(
                controller: _stage,
                onClear: () => _clearStage(labels),
                onExpand: () => _setPresentation(true),
                onEdit: _editScenery,
                onLayers: () async {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => StageLayers(controller: _stage),
                  );
                  if (mounted) setState(() {});
                },
                recordingControl: _recordingControl(labels),
                onDiscard: _recorder.hasUnsavedRecording && !_recordingBusy
                    ? () => _discardRecording(labels)
                    : null,
                recordingStatus: _recorder.error != null
                    ? labels.recordingFailed
                    : _savedNotice != null && !_recorder.isRecording
                    ? labels.recordingSaved
                    : null,
              ),
            if ((_page == StudioPage.figures || _page == StudioPage.scenery) &&
                selected.isNotEmpty)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            labels.selected(selected.length),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openPage(StudioPage.stage),
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: Text(labels.play),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PresentationButton extends StatelessWidget {
  const _PresentationButton({
    required this.onPressed,
    required this.label,
    this.recording = false,
  });

  final VoidCallback? onPressed;
  final String label;
  final bool recording;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.primary,
      backgroundColor: Colors.white,
    ),
    onPressed: onPressed,
    icon: recording ? const RecordingDot(recording: true) : null,
    label: Text(label),
  );
}

class _LibraryNotice extends StatelessWidget {
  const _LibraryNotice({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(message),
      TextButton(onPressed: onRetry, child: Text(retryLabel)),
    ],
  );
}
