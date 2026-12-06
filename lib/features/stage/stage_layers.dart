import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import 'stage_controller.dart';

class StageLayers extends StatelessWidget {
  const StageLayers({super.key, required this.controller});
  final StageController controller;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final labels = StudioStrings(locale);
    return AlertDialog(
      title: Text(labels.layers),
      content: SizedBox(
        width: 380,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final items = controller.items.toList().reversed.toList();
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (items.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(labels.layersHint),
                  ),
                Flexible(
                  child: SizedBox(
                    width: double.maxFinite,
                    height: (items.length * 60.0).clamp(60.0, 360.0),
                    child: ReorderableListView.builder(
                      itemCount: items.length,
                      buildDefaultDragHandles: false,
                      onReorderItem: (from, to) => controller.reorderLayer(
                        items.length - 1 - from,
                        items.length - 1 - to,
                      ),
                      itemBuilder: (context, index) {
                        final item = items[index], name = item.nameFor(locale);
                        return ListTile(
                          key: ObjectKey(item),
                          leading: SizedBox.square(
                            dimension: 40,
                            child: Image(
                              image: item.thumbnailProvider,
                              fit: BoxFit.contain,
                              // Mipmap filtering blanks the dialog on some X11 GPUs.
                              filterQuality: FilterQuality.low,
                            ),
                          ),
                          title: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: labels.removeLayer(name),
                                icon: const Icon(Icons.close_rounded, size: 19),
                                onPressed: () {
                                  controller.removeItem(item);
                                  if (controller.items.isEmpty)
                                    Navigator.pop(context);
                                },
                              ),
                              if (items.length > 1)
                                ReorderableDragStartListener(
                                  index: index,
                                  child: const MouseRegion(
                                    cursor: SystemMouseCursors.grab,
                                    child: SizedBox.square(
                                      dimension: 44,
                                      child: Icon(Icons.drag_handle),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(labels.done),
        ),
      ],
    );
  }
}
