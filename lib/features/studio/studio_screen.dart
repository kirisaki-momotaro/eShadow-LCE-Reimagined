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
import '../stage/stage_inspector.dart';
import '../stage/stage_toolbar.dart';
import '../stage/stage_layers.dart';
import '../stage/stage_view.dart';
import '../video_editor/video_editor_screen.dart';
import 'studio_header.dart';

enum _RecordingNotice { saved, failed, saveFailed }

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
  Timer? _recordingNoticeTimer;
  _RecordingNotice? _recordingNotice;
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
    _recordingNoticeTimer?.cancel();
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
    if (confirmed == true && mounted) setState(_stage.clear);
  }

  void _recordingChanged() => setState(() {});

  void _reportRecording(_RecordingNotice notice) {
    _recordingNoticeTimer?.cancel();
    setState(() {
      _recordingNotice = notice;
      _recordingNoticeTimer = Timer(
        Duration(seconds: notice == _RecordingNotice.saved ? 2 : 4),
        () {
          if (mounted) setState(() => _recordingNotice = null);
        },
      );
    });
  }

  Future<void> _recordingAction(
    Future<void> Function() action,
    _RecordingNotice failure,
  ) async {
    if (_recordingBusy) return;
    _recordingNoticeTimer?.cancel();
    setState(() {
      _recordingBusy = true;
      _recordingNotice = null;
    });
    try {
      await action();
    } catch (error) {
      debugPrint('Recording operation failed: $error');
      if (mounted) _reportRecording(failure);
    } finally {
      if (mounted) setState(() => _recordingBusy = false);
    }
  }

  Future<VideoProject> _openProject() => _project ??= VideoProject.open();

  Future<void> _appendRecording() => _recordingAction(() async {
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
    if (mounted && !_presenting) _reportRecording(_RecordingNotice.saved);
  }, _RecordingNotice.saveFailed);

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
      }, _RecordingNotice.failed);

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
        onPressed: busy ? null : _appendRecording,
        icon: const RecordingDot(recording: true),
        label: Text(
          labels.stopRecording,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    if (_recorder.hasUnsavedRecording) {
      return FilledButton(
        style: style,
        onPressed: busy ? null : _appendRecording,
        child: Text(
          labels.saveRecording,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    return FilledButton.icon(
      style: style,
      icon: const RecordingDot(recording: false),
      onPressed: busy
          ? null
          : () => _recordingAction(_recorder.start, _RecordingNotice.failed),
      label: Text(
        labels.startRecording,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Future<void> _setPresentation(bool enabled) async {
    if (_presenting == enabled) return;
    setState(() => _presenting = enabled);
    if (enabled) _stageFocus.requestFocus();
    try {
      await setPresentationFullscreen(enabled);
    } catch (error) {
      debugPrint('Could not change window presentation mode: $error');
    }
  }

  void _openPage(StudioPage page) => setState(() => _page = page);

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

    final recordingMessage = switch (_recordingNotice) {
      _RecordingNotice.saved => labels.recordingSaved,
      _RecordingNotice.failed => labels.recordingFailed,
      _RecordingNotice.saveFailed => labels.recordingSaveFailed,
      null => _recorder.error == null ? null : labels.recordingFailed,
    };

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
            if (_page == StudioPage.stage && !_presenting)
              CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape):
                      _stage.clearSelection,
                },
                child: StageInspector(
                  controller: _stage,
                  onClose: _stage.clearSelection,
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
                        else
                          const SingleActivator(LogicalKeyboardKey.escape):
                              _stage.clearSelection,
                      },
                      child: Focus(
                        focusNode: _stageFocus,
                        autofocus: true,
                        child: Listener(
                          onPointerDown: (_) => _stageFocus.requestFocus(),
                          child: ColoredBox(
                            color: colors.primary,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _stage.clearSelection,
                                ),
                                Padding(
                                  key: const ValueKey('stage-artwork'),
                                  padding: _presenting
                                      ? EdgeInsets.zero
                                      : const EdgeInsets.fromLTRB(
                                          16,
                                          12,
                                          16,
                                          4,
                                        ),
                                  child: StageView(
                                    controller: _stage,
                                    recorder: _recorder,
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
                                                : _appendRecording,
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
                                if (recordingMessage case final message?)
                                  Positioned(
                                    left: 12,
                                    right: 12,
                                    bottom: 12,
                                    child: IgnorePointer(
                                      child: Center(
                                        heightFactor: 1,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 420,
                                          ),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: colors.primary,
                                              border: Border.all(
                                                color: const Color(0xff656565),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 8,
                                                  ),
                                              child: Semantics(
                                                liveRegion: true,
                                                child: Text(
                                                  message,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: colors.onPrimary,
                                                  ),
                                                ),
                                              ),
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
