import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class VideoTrimHandle extends StatelessWidget {
  const VideoTrimHandle({
    super.key,
    required this.label,
    required this.leading,
    required this.enabled,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    required this.onCancel,
    required this.onStep,
  });

  final String label;
  final bool leading, enabled;
  final ValueChanged<double> onStart, onUpdate;
  final VoidCallback onEnd, onCancel;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Focus(
      onKeyEvent: (_, event) {
        if (!enabled || event is KeyUpEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowRight) {
          onStep(key == LogicalKeyboardKey.arrowLeft ? -1 : 1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (context) => Semantics(
          label: label,
          onIncrease: enabled ? () => onStep(1) : null,
          onDecrease: enabled ? () => onStep(-1) : null,
          child: MouseRegion(
            cursor: enabled
                ? SystemMouseCursors.resizeLeftRight
                : MouseCursor.defer,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onTap: enabled ? () => Focus.of(context).requestFocus() : null,
              onHorizontalDragStart: enabled
                  ? (details) => onStart(details.globalPosition.dx)
                  : null,
              onHorizontalDragUpdate: enabled
                  ? (details) => onUpdate(details.globalPosition.dx)
                  : null,
              onHorizontalDragEnd: enabled ? (_) => onEnd() : null,
              onHorizontalDragCancel: enabled ? onCancel : null,
              child: Align(
                alignment: leading
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  width: Focus.of(context).hasFocus ? 18 : 13,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xfff4f4f4),
                    borderRadius: BorderRadius.horizontal(
                      left: leading ? const Radius.circular(5) : Radius.zero,
                      right: leading ? Radius.zero : const Radius.circular(5),
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 2,
                      height: 23,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
