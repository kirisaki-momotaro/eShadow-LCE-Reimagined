import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import 'stage_controller.dart';

enum _StageAction { scenery, help, clear, discard }

class StageToolbar extends StatelessWidget {
  const StageToolbar({
    super.key,
    required this.controller,
    required this.onClear,
    required this.onExpand,
    required this.onEdit,
    required this.recordingControl,
    required this.recordingStatus,
    this.onDiscard,
  });

  final StageController controller;
  final VoidCallback onClear;
  final VoidCallback onExpand;
  final VoidCallback onEdit;
  final Widget recordingControl;
  final String? recordingStatus;
  final VoidCallback? onDiscard;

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
      listenable: controller,
      builder: (context, child) {
        final hasScenery = controller.items.any((item) => !item.isFigure);

        final colors = Theme.of(context).colorScheme;
        return Container(
          width: double.infinity,
          color: colors.primary,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Column(
              children: [
                DecoratedBox(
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
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        IconButton(
                          tooltip: labels.expandStage,
                          color: colors.onPrimary,
                          onPressed: onExpand,
                          icon: const Icon(
                            Icons.open_in_full_rounded,
                            size: 20,
                          ),
                        ),
                        recordingControl,
                        PopupMenuButton<_StageAction>(
                          tooltip: labels.more,
                          color: const Color(0xff292929),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0xff505050)),
                          ),
                          offset: Offset(
                            0,
                            -48.0 *
                                    (1 +
                                        (hasScenery ? 1 : 0) +
                                        (controller.items.isNotEmpty ? 1 : 0) +
                                        (onDiscard != null ? 1 : 0)) -
                                16,
                          ),
                          icon: Icon(
                            Icons.more_horiz_rounded,
                            color: colors.onPrimary,
                          ),
                          onSelected: (action) {
                            switch (action) {
                              case _StageAction.scenery:
                                onEdit();
                              case _StageAction.help:
                                _help(context, labels);
                              case _StageAction.clear:
                                onClear();
                              case _StageAction.discard:
                                onDiscard?.call();
                            }
                          },
                          itemBuilder: (context) => [
                            if (hasScenery)
                              PopupMenuItem(
                                value: _StageAction.scenery,
                                child: Text(
                                  labels.editScenery,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            PopupMenuItem(
                              value: _StageAction.help,
                              child: Text(
                                labels.stageHelp,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            if (controller.items.isNotEmpty)
                              PopupMenuItem(
                                value: _StageAction.clear,
                                child: Text(
                                  labels.clearStage,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            if (onDiscard != null)
                              PopupMenuItem(
                                value: _StageAction.discard,
                                child: Text(
                                  labels.discardRecording,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (recordingStatus case final message?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        message,
                        style: TextStyle(color: colors.onPrimary),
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
