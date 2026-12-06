import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import 'stage_controller.dart';

class StageToolbar extends StatefulWidget {
  const StageToolbar({
    super.key,
    required this.controller,
    required this.onClear,
    required this.onExpand,
    required this.onEdit,
    this.onLayers,
    required this.recordingControl,
    required this.recordingStatus,
    this.onDiscard,
  });

  final StageController controller;
  final VoidCallback onClear;
  final VoidCallback onExpand;
  final VoidCallback onEdit;
  final VoidCallback? onLayers;
  final Widget recordingControl;
  final String? recordingStatus;
  final VoidCallback? onDiscard;

  @override
  State<StageToolbar> createState() => _StageToolbarState();
}

class _StageToolbarState extends State<StageToolbar> {
  bool _expanded = false;

  void _close() {
    if (_expanded) setState(() => _expanded = false);
  }

  Widget _action(String label, VoidCallback run) => TextButton(
    style: TextButton.styleFrom(foregroundColor: Colors.white),
    onPressed: () {
      _close();
      run();
    },
    child: Text(label),
  );

  void _help(BuildContext context, StudioStrings labels) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(labels.stageHelp),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(labels.emptyStageHint),
              const SizedBox(height: 12),
              Text(labels.stageHint),
              const SizedBox(height: 12),
              Text(labels.sceneryGestureHint),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(labels.done),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final labels = StudioStrings(locale);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, child) {
        final hasScenery = widget.controller.items.any(
          (item) => !item.isFigure,
        );

        final colors = Theme.of(context).colorScheme;
        return Container(
          width: double.infinity,
          color: colors.primary,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Column(
              children: [
                if (widget.recordingStatus case final message?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        message,
                        style: TextStyle(color: colors.onPrimary),
                      ),
                    ),
                  ),
                TapRegion(
                  onTapOutside: (_) => _close(),
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape): _close,
                    },
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xff2b2b2b),
                          border: Border.all(color: const Color(0xff545454)),
                          borderRadius: BorderRadius.circular(36),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: labels.expandStage,
                                color: colors.onPrimary,
                                onPressed: () {
                                  _close();
                                  widget.onExpand();
                                },
                                icon: const Icon(
                                  Icons.open_in_full_rounded,
                                  size: 20,
                                ),
                              ),
                              widget.recordingControl,
                              if (_expanded)
                                Flexible(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (widget.onLayers != null &&
                                            widget.controller.items.isNotEmpty)
                                          _action(
                                            labels.layers,
                                            widget.onLayers!,
                                          ),
                                        if (hasScenery)
                                          _action(
                                            labels.editScenery,
                                            widget.onEdit,
                                          ),
                                        _action(
                                          labels.stageHelp,
                                          () => _help(context, labels),
                                        ),
                                        if (widget.controller.items.isNotEmpty)
                                          _action(
                                            labels.clearStage,
                                            widget.onClear,
                                          ),
                                        if (widget.onDiscard
                                            case final discard?)
                                          _action(
                                            labels.discardRecording,
                                            discard,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              IconButton(
                                tooltip: _expanded ? labels.done : labels.more,
                                color: colors.onPrimary,
                                onPressed: () =>
                                    setState(() => _expanded = !_expanded),
                                icon: Icon(
                                  _expanded
                                      ? Icons.close_rounded
                                      : Icons.more_horiz_rounded,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
