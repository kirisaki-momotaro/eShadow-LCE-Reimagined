import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';

enum StudioPage { figures, scenery, stage, videoEditor }

class StudioHeader extends StatelessWidget {
  const StudioHeader({
    super.key,
    required this.current,
    required this.labels,
    required this.lockedToStage,
    required this.onPageChanged,
    required this.onLanguageChanged,
  });

  final StudioPage current;
  final StudioStrings labels;
  final bool lockedToStage;
  final ValueChanged<StudioPage> onPageChanged;
  final ValueChanged<Locale> onLanguageChanged;

  static const _paper = Color(0xfff3e5bf);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final navigation = Wrap(
      spacing: 5,
      runSpacing: 4,
      children: [
        _destination(
          context,
          StudioPage.figures,
          labels.figures,
          Icons.person_outline,
        ),
        _destination(
          context,
          StudioPage.scenery,
          labels.scenery,
          Icons.landscape_outlined,
        ),
        _destination(
          context,
          StudioPage.stage,
          labels.stage,
          Icons.theater_comedy_outlined,
        ),
        _destination(
          context,
          StudioPage.videoEditor,
          labels.videoEditor,
          Icons.movie_outlined,
        ),
      ],
    );
    final language = PopupMenuButton<Locale>(
      tooltip: labels.language,
      initialValue: Localizations.localeOf(context),
      onSelected: onLanguageChanged,
      itemBuilder: (context) => const [
        PopupMenuItem(value: Locale('en'), child: Text('English')),
        PopupMenuItem(value: Locale('el'), child: Text('Ελληνικά')),
      ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, color: _paper, size: 18),
            const SizedBox(width: 7),
            Text(labels.activeLanguage, style: const TextStyle(color: _paper)),
            const Icon(Icons.expand_more, color: _paper, size: 16),
          ],
        ),
      ),
    );
    const brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 45,
          child: DecoratedBox(
            decoration: BoxDecoration(color: _paper, shape: BoxShape.circle),
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Image(
                image: ExactAssetImage(
                  'assets/catalog/Figures/ShadowTheater/Karagkiozis_1024.png',
                  scale: 10,
                ),
                fit: BoxFit.none,
                alignment: Alignment(.72, .68),
                color: Color(0xff26221c),
                colorBlendMode: BlendMode.srcIn,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        SizedBox(width: 8),
        Text(
          'eShadow',
          style: TextStyle(
            color: _paper,
            fontFamily: 'DejaVu Serif',
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -.8,
          ),
        ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primary,
        border: const Border(bottom: BorderSide(color: Color(0xff61543b))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(900)) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [brand, language],
                    ),
                  ),
                  const SizedBox(height: 8),
                  navigation,
                ],
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
            child: Row(
              children: [
                brand,
                const SizedBox(width: 30),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: navigation,
                  ),
                ),
                language,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    StudioPage page,
    String title,
    IconData icon,
  ) {
    final colors = Theme.of(context).colorScheme;
    final selected = current == page;
    return Semantics(
      selected: selected,
      child: TextButton.icon(
        onPressed: lockedToStage && page != StudioPage.stage
            ? null
            : () => onPageChanged(page),
        style: TextButton.styleFrom(
          backgroundColor: selected ? _paper : null,
          foregroundColor: selected ? colors.primary : const Color(0xffece6d8),
          disabledForegroundColor: const Color(0xffa59b85),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        icon: Icon(icon, size: 19),
        label: Text(title),
      ),
    );
  }
}
