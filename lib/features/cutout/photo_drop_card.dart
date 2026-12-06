import 'package:material_ui/material_ui.dart';

import '../../desktop_assets.dart';
import '../../l10n/cutout_strings.dart';

class PhotoDropCard extends StatelessWidget {
  const PhotoDropCard({
    super.key,
    required this.figure,
    required this.dragging,
    required this.onOpen,
    required this.labels,
  });

  final bool figure;
  final bool dragging;
  final VoidCallback? onOpen;
  final CutoutStrings labels;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
    decoration: BoxDecoration(
      color: dragging ? const Color(0xffdcdcdc) : const Color(0xffebebeb),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: dragging ? Colors.black : const Color(0xffc7c7c7),
        width: 2,
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Transform.rotate(
            angle: -.07,
            child: Container(
              width: 134,
              height: 118,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x30222222),
                    offset: Offset(3, 5),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Image(
                image: ExactAssetImage(
                  figure
                      ? 'assets/catalog/Figures/ShadowTheater/Karagkiozis_Thumb.png'
                      : 'assets/catalog/Sceneries/ShadowTheater/KalyvaKaragkiozi.png',
                  bundle: desktopAssets,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          labels.dropTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'DejaVu Serif',
            fontSize: 34,
            height: 1.06,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(labels.creatorHint, textAlign: TextAlign.center),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: onOpen,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(labels.openPhoto),
        ),
      ],
    ),
  );
}
