import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import 'stage_controller.dart';

class SceneryInspector extends StatelessWidget {
  const SceneryInspector({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final StageController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final labels = StudioStrings(locale);
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, child) {
          final backdrop = controller.backdrop;
          final active = controller.backdropSelected
              ? backdrop
              : controller.selectedProp?.item;
          final pinned = controller.selectedSceneryPinned;
          final canTransform = active != null && !pinned;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: PopupMenuButton<VoidCallback>(
                      tooltip: labels.selectScenery,
                      onSelected: (select) => select(),
                      itemBuilder: (context) => [
                        if (backdrop != null)
                          CheckedPopupMenuItem(
                            value: controller.selectBackdrop,
                            checked: controller.backdropSelected,
                            child: Text(backdrop.nameFor(locale)),
                          ),
                        for (final prop in controller.objects)
                          if (!prop.item.isFigure)
                            CheckedPopupMenuItem(
                              value: () => controller.selectProp(prop),
                              checked: controller.selectedProp == prop,
                              child: Text(prop.item.nameFor(locale)),
                            ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                active?.nameFor(locale) ?? labels.selectScenery,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(Icons.expand_more, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: active == null
                        ? null
                        : controller.toggleSelectedSceneryPin,
                    tooltip: pinned ? labels.unpin : labels.pin,
                    icon: Icon(
                      pinned ? Icons.push_pin : Icons.push_pin_outlined,
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: labels.done,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Divider(height: 1, color: colors.outlineVariant),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  IconButton(
                    onPressed: !canTransform
                        ? null
                        : () => controller.scaleSelectedScenery(1 / 1.15),
                    tooltip: labels.smaller,
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    onPressed: !canTransform
                        ? null
                        : () => controller.scaleSelectedScenery(1.15),
                    tooltip: labels.larger,
                    icon: const Icon(Icons.add),
                  ),
                  IconButton(
                    onPressed: !canTransform
                        ? null
                        : () => controller.rotateSelectedScenery(-math.pi / 12),
                    tooltip: labels.turnLeft,
                    icon: const Icon(Icons.rotate_left),
                  ),
                  IconButton(
                    onPressed: !canTransform
                        ? null
                        : () => controller.rotateSelectedScenery(math.pi / 12),
                    tooltip: labels.turnRight,
                    icon: const Icon(Icons.rotate_right),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
