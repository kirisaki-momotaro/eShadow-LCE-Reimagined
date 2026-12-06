import 'package:material_ui/material_ui.dart';

class RecordingDot extends StatefulWidget {
  const RecordingDot({super.key, required this.recording});

  final bool recording;

  @override
  State<RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<RecordingDot>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    lowerBound: .48,
    value: 1,
    duration: const Duration(milliseconds: 720),
  );

  void _sync() {
    if (widget.recording && !MediaQuery.disableAnimationsOf(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RecordingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recording != widget.recording) _sync();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _pulse,
    child: const DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xffed3e48),
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: 9),
    ),
  );
}
