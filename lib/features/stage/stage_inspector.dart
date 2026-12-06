import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import 'stage_controller.dart';

class StageInspector extends StatelessWidget {
  const StageInspector({
    super.key,
    required this.controller,
    required this.onClose,
    this.onSelectionChanged,
  });

  final StageController controller;
  final VoidCallback onClose;
  final VoidCallback? onSelectionChanged;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final labels = StudioStrings(locale);
    final colors = Theme.of(context).colorScheme;
    final scroll = ScrollConfiguration.of(context);
    return Material(
      color: colors.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                height: 52,
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, child) {
                    final backdrop = controller.backdrop;
                    final active = controller.selectedItem;
                    final scenery = controller.hasSelectedScenery;
                    final pinned = controller.selectedSceneryPinned;
                    final editable = active != null && !pinned;
                    void resize(double factor) {
                      if (scenery) {
                        controller.scaleSelectedScenery(factor);
                      } else if (controller.selectedObject case final figure?) {
                        controller.scaleFigure(figure, factor);
                      }
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) => Row(
                        children: [
                          SizedBox(
                            width: (constraints.maxWidth * .4).clamp(
                              104.0,
                              250.0,
                            ),
                            child: PopupMenuButton<VoidCallback>(
                              tooltip: labels.selectStageItem,
                              position: PopupMenuPosition.under,
                              enabled:
                                  backdrop != null ||
                                  controller.objects.isNotEmpty,
                              onSelected: (select) {
                                select();
                                onSelectionChanged?.call();
                              },
                              itemBuilder: (context) => [
                                if (backdrop != null)
                                  CheckedPopupMenuItem(
                                    value: controller.selectBackdrop,
                                    checked: controller.backdropSelected,
                                    child: Text(backdrop.nameFor(locale)),
                                  ),
                                for (final object in controller.objects)
                                  CheckedPopupMenuItem(
                                    value: () =>
                                        controller.selectObject(object),
                                    checked:
                                        controller.selectedObject == object,
                                    child: Text(object.item.nameFor(locale)),
                                  ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        active?.nameFor(locale) ??
                                            labels.selectStageItem,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.expand_more, size: 16),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (scenery)
                            IconButton(
                              onPressed: controller.toggleSelectedSceneryPin,
                              tooltip: pinned ? labels.unpin : labels.pin,
                              icon: Icon(
                                pinned
                                    ? Icons.push_pin
                                    : Icons.push_pin_outlined,
                              ),
                            ),
                          const VerticalDivider(
                            width: 12,
                            indent: 12,
                            endIndent: 12,
                          ),
                          Expanded(
                            child: ScrollConfiguration(
                              behavior: scroll.copyWith(
                                dragDevices: {
                                  ...scroll.dragDevices,
                                  PointerDeviceKind.mouse,
                                },
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    IconButton(
                                      onPressed: editable
                                          ? () => resize(1 / 1.15)
                                          : null,
                                      tooltip: labels.smaller,
                                      icon: const Icon(Icons.remove),
                                    ),
                                    IconButton(
                                      onPressed: editable
                                          ? () => resize(1.15)
                                          : null,
                                      tooltip: labels.larger,
                                      icon: const Icon(Icons.add),
                                    ),
                                    if (scenery)
                                      IconButton(
                                        onPressed: editable
                                            ? () => controller
                                                  .rotateSelectedScenery(
                                                    -math.pi / 12,
                                                  )
                                            : null,
                                        tooltip: labels.turnLeft,
                                        icon: const Icon(Icons.rotate_left),
                                      ),
                                    if (scenery)
                                      IconButton(
                                        onPressed: editable
                                            ? () => controller
                                                  .rotateSelectedScenery(
                                                    math.pi / 12,
                                                  )
                                            : null,
                                        tooltip: labels.turnRight,
                                        icon: const Icon(Icons.rotate_right),
                                      ),
                                    IconButton(
                                      onPressed: editable
                                          ? controller.flipSelected
                                          : null,
                                      tooltip: labels.flipHorizontally,
                                      icon: const Icon(Icons.flip),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: active == null ? null : onClose,
                            tooltip: labels.deselectStageItem,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
