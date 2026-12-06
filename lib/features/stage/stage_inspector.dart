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
    final theme = Theme.of(context);
    final frame = theme.colorScheme.primary;
    final ink = theme.colorScheme.onPrimary;
    return Material(
      color: frame,
      child: SizedBox(
        height: 64,
        width: double.infinity,
        child: Center(
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final active = controller.selectedItem;
              final scenery = controller.hasSelectedScenery;
              final pinned = controller.selectedSceneryPinned;
              void resize(double factor) {
                if (scenery) {
                  controller.scaleSelectedScenery(factor);
                } else if (controller.selectedObject case final figure?) {
                  controller.scaleFigure(figure, factor);
                }
              }

              return ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    ...ScrollConfiguration.of(context).dragDevices,
                    PointerDeviceKind.mouse,
                  },
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Material(
                    color: const Color(0xff2b2b2b),
                    shape: const StadiumBorder(
                      side: BorderSide(color: Color(0xff545454)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: IconButtonTheme(
                      data: IconButtonThemeData(
                        style: IconButton.styleFrom(
                          foregroundColor: ink,
                          disabledForegroundColor: Colors.white38,
                          iconSize: 19,
                          minimumSize: const Size(44, 44),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<VoidCallback>(
                            tooltip: labels.selectStageItem,
                            position: PopupMenuPosition.under,
                            enabled: controller.items.isNotEmpty,
                            onSelected: (select) {
                              select();
                              onSelectionChanged?.call();
                            },
                            itemBuilder: (context) => [
                              if (controller.backdrop case final backdrop?)
                                CheckedPopupMenuItem(
                                  value: controller.selectBackdrop,
                                  checked: controller.backdropSelected,
                                  child: Text(backdrop.nameFor(locale)),
                                ),
                              for (final object in controller.objects)
                                CheckedPopupMenuItem(
                                  value: () => controller.selectObject(object),
                                  checked: controller.selectedObject == object,
                                  child: Text(object.item.nameFor(locale)),
                                ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: SizedBox(
                                height: 44,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (active != null) ...[
                                      SizedBox.square(
                                        dimension: 26,
                                        child: Image(
                                          image: active.thumbnailProvider,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 168,
                                      ),
                                      child: Text(
                                        active?.nameFor(locale) ??
                                            labels.selectStageItem,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(color: ink),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.expand_more,
                                      size: 16,
                                      color: ink,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (active != null) ...[
                            Container(
                              width: 1,
                              height: 20,
                              color: Colors.white24,
                            ),
                            IconButton(
                              tooltip: labels.smaller,
                              onPressed: pinned ? null : () => resize(1 / 1.15),
                              icon: const Icon(Icons.remove),
                            ),
                            IconButton(
                              tooltip: labels.larger,
                              onPressed: pinned ? null : () => resize(1.15),
                              icon: const Icon(Icons.add),
                            ),
                            if (scenery) ...[
                              IconButton(
                                tooltip: labels.turnLeft,
                                onPressed: pinned
                                    ? null
                                    : () => controller.rotateSelectedScenery(
                                        -math.pi / 12,
                                      ),
                                icon: const Icon(Icons.rotate_left),
                              ),
                              IconButton(
                                tooltip: labels.turnRight,
                                onPressed: pinned
                                    ? null
                                    : () => controller.rotateSelectedScenery(
                                        math.pi / 12,
                                      ),
                                icon: const Icon(Icons.rotate_right),
                              ),
                            ],
                            IconButton(
                              tooltip: labels.flipHorizontally,
                              onPressed: pinned
                                  ? null
                                  : controller.flipSelected,
                              icon: const Icon(Icons.flip),
                            ),
                            if (scenery)
                              IconButton(
                                tooltip: pinned ? labels.unpin : labels.pin,
                                onPressed: controller.toggleSelectedSceneryPin,
                                icon: Icon(
                                  pinned
                                      ? Icons.push_pin
                                      : Icons.push_pin_outlined,
                                ),
                              ),
                            Container(
                              width: 1,
                              height: 20,
                              color: Colors.white24,
                            ),
                            IconButton(
                              tooltip: labels.deselectStageItem,
                              onPressed: onClose,
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
