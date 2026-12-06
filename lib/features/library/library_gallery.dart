import 'package:material_ui/material_ui.dart';

import '../../l10n/studio_strings.dart';
import 'catalog.dart';

class LibraryGallery extends StatelessWidget {
  const LibraryGallery({
    super.key,
    required this.items,
    required this.isFigure,
    required this.selected,
    required this.onToggle,
    required this.onCreate,
    this.status,
  });

  final List<CatalogItem> items;
  final bool isFigure;
  final Set<CatalogItem> selected;
  final ValueChanged<CatalogItem> onToggle;
  final VoidCallback onCreate;
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labels = StudioStrings(Localizations.localeOf(context));

    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = constraints.maxWidth >= 900 ? 48.0 : 24.0;
        final inset = ((constraints.maxWidth - 1312) / 2).clamp(
          margin,
          double.infinity,
        );
        final width = constraints.maxWidth - inset * 2;
        final compact = width < 600;
        return CustomScrollView(
          key: PageStorageKey(isFigure),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, compact ? 30 : 40, inset, 24),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 24,
                  runSpacing: 20,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 450),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              isFigure ? labels.figures : labels.scenery,
                              style: TextStyle(
                                fontSize: compact ? 45 : 64,
                                height: 1.1,
                                letterSpacing: compact ? -2.0 : -3.4,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isFigure ? labels.figuresHint : labels.sceneryHint,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 16,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: onCreate,
                      icon: const Icon(Icons.add, size: 20),
                      label: Text(
                        isFigure ? labels.createFigure : labels.createScenery,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (status != null)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 20),
                sliver: SliverToBoxAdapter(child: status),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(inset, 0, inset, 30),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: (width / 224).floor().clamp(2, 5),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  mainAxisExtent:
                      (compact ? 198 : 225) +
                      (MediaQuery.textScalerOf(context).scale(30) - 30),
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return _LibraryTile(
                    key: ValueKey(item.id),
                    item: item,
                    selected: selected.contains(item),
                    onTap: () => onToggle(item),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final CatalogItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);
    final labels = StudioStrings(locale);
    final name = item.nameFor(locale);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
        width: selected ? 2 : 1,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.white,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          mouseCursor: SystemMouseCursors.click,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Ink(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          colors: [Color(0xfffaf9f7), Color(0xffeeebe6)],
                          radius: .85,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(item.isFigure ? 16 : 12),
                      child: Image(
                        image: item.thumbnailProvider,
                        excludeFromSemantics: true,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          Icons.broken_image_outlined,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (selected)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.primary,
                          ),
                          child: SizedBox.square(
                            dimension: 28,
                            child: Icon(
                              Icons.check,
                              color: colors.onPrimary,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!item.isFigure)
                      Text(
                        item.fullScreenScenery ? labels.backdrop : labels.prop,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
