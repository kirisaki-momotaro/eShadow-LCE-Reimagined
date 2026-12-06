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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
              padding: EdgeInsets.fromLTRB(inset, compact ? 24 : 34, inset, 24),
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
                              style: theme.textTheme.displayMedium?.copyWith(
                                color: colors.onSurface,
                                fontFamily: 'serif',
                                fontSize: compact ? 43 : 59,
                                height: 1.07,
                                letterSpacing: compact ? -1.6 : -2.2,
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
                  crossAxisCount: (width / 210).floor().clamp(2, 5),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 18,
                  mainAxisExtent:
                      (compact ? 206 : 238) +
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final labels = StudioStrings(locale);
    final name = item.nameFor(locale);
    final mat = colors.surfaceContainerHighest;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: selected ? colors.primary : colors.outlineVariant,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: mat),
                        Padding(
                          padding: EdgeInsets.all(item.isFigure ? 9 : 12),
                          child: Image(
                            image: ResizeImage.resizeIfNeeded(
                              420,
                              null,
                              item.isFigure || item.fullScreenScenery
                                  ? item.thumbnailProvider
                                  : item.imageProvider,
                            ),
                            color: item.isFigure && item.imagePath == null
                                ? mat
                                : null,
                            colorBlendMode: BlendMode.modulate,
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
                            top: 9,
                            right: 9,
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
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 7, 2, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!item.isFigure)
                      Text(
                        item.fullScreenScenery ? labels.backdrop : labels.prop,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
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
