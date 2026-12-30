import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/ampere_colors.dart';
import '../../theme/ampere_typography.dart';
import '../../theme/analytics_tokens.dart';
import 'analytics_charts.dart';
import 'analytics_kit.dart';

/// Une colonne de [SortableTable].
class TableCol<T> {
  const TableCol({
    required this.label,
    required this.text,
    this.sortKey,
    this.numeric = false,
    this.flex = 2,
    this.minWidth = 96,
    this.share,
    this.cell,
  });

  final String label;

  /// Texte de la cellule (aussi cherché et lu par le lecteur d'écran).
  final String Function(T row) text;

  /// Clé de tri ; `null` : colonne non triable.
  final Comparable<dynamic> Function(T row)? sortKey;

  /// Chiffres : alignés à droite, en chiffres tabulaires.
  final bool numeric;
  final int flex;
  final double minWidth;

  /// Part (0..1) dessinée en mini-barre sous le chiffre.
  final double Function(T row)? share;

  /// Cellule sur mesure (pastille d'état…) ; remplace le texte affiché.
  final Widget Function(BuildContext context, T row)? cell;
}

/// Tableau aéré : en-têtes collants (les lignes défilent dessous), tri par
/// colonne, recherche, pagination, chiffres à droite, mini-barres.
class SortableTable<T> extends StatefulWidget {
  const SortableTable({
    super.key,
    required this.columns,
    required this.rows,
    this.initialSort,
    this.ascending = false,
    this.searchable = true,
    this.pageSize = 10,
    this.onRowTap,
    this.emptyMessage = 'Aucune ligne.',
    this.maxBodyHeight = 480,
  });

  final List<TableCol<T>> columns;
  final List<T> rows;

  /// Colonne triée au départ.
  final int? initialSort;
  final bool ascending;
  final bool searchable;
  final int pageSize;
  final void Function(T row)? onRowTap;
  final String emptyMessage;
  final double maxBodyHeight;

  @override
  State<SortableTable<T>> createState() => _SortableTableState<T>();
}

class _SortableTableState<T> extends State<SortableTable<T>> {
  late int? _sort = widget.initialSort;
  late bool _asc = widget.ascending;
  String _query = '';
  int _page = 0;

  static const _rowHeight = 48.0;

  List<T> get _visible {
    final q = _query.trim().toLowerCase();
    final rows = q.isEmpty
        ? [...widget.rows]
        : [
            for (final r in widget.rows)
              if (widget.columns.any((c) => c.text(r).toLowerCase().contains(q)))
                r,
          ];
    final key = _sort == null ? null : widget.columns[_sort!].sortKey;
    if (key != null) {
      rows.sort((a, b) => _asc ? key(a).compareTo(key(b)) : key(b).compareTo(key(a)));
    }
    return rows;
  }

  void _toggleSort(int i) => setState(() {
    if (_sort == i) {
      _asc = !_asc;
    } else {
      _sort = i;
      _asc = !widget.columns[i].numeric;
    }
    _page = 0;
  });

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final rows = _visible;
    final pages = rows.isEmpty ? 1 : (rows.length / widget.pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final slice = rows.skip(page * widget.pageSize).take(widget.pageSize).toList();
    final minWidth = widget.columns.fold<double>(0, (s, col) => s + col.minWidth);

    Widget table(double width) => SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // En-tête : reste en place pendant que les lignes défilent.
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                for (final (i, col) in widget.columns.indexed)
                  Expanded(
                    flex: col.flex,
                    child: _HeaderCell(
                      label: col.label,
                      numeric: col.numeric,
                      sorted: _sort == i ? (_asc ? 1 : -1) : 0,
                      onTap: col.sortKey == null ? null : () => _toggleSort(i),
                    ),
                  ),
              ],
            ),
          ),
          if (slice.isEmpty)
            AnalyticsEmpty(
              message: _query.isEmpty
                  ? widget.emptyMessage
                  : 'Rien ne correspond à « $_query ».',
              height: 120,
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.maxBodyHeight),
              child: ListView.builder(
                shrinkWrap: true,
                primary: false,
                itemCount: slice.length,
                itemExtent: _rowHeight,
                itemBuilder: (context, k) {
                  final row = slice[k];
                  final tap = widget.onRowTap;
                  return InkWell(
                    onTap: tap == null ? null : () => tap(row),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: Space.md),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.lineSoft)),
                      ),
                      child: Row(
                        children: [
                          for (final col in widget.columns)
                            Expanded(
                              flex: col.flex,
                              child: _Cell(col: col, row: row),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.searchable && widget.rows.length > 5) ...[
          SizedBox(
            height: 40,
            child: TextField(
              onChanged: (v) => setState(() {
                _query = v;
                _page = 0;
              }),
              style: AmpereType.bodyDesktop,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Rechercher',
                prefixIcon: Icon(LucideIcons.search, size: 16, color: c.ink3),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(height: Space.md),
        ],
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= minWidth
              ? table(box.maxWidth)
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: table(minWidth),
                ),
        ),
        if (pages > 1)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${page * widget.pageSize + 1}–'
                    '${page * widget.pageSize + slice.length} sur ${rows.length}',
                    style: AmpereType.metaDesktop.copyWith(
                      color: c.ink3,
                      fontFeatures: AmpereType.tabular,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Page précédente',
                  onPressed: page == 0 ? null : () => setState(() => _page = page - 1),
                  icon: const Icon(LucideIcons.chevronLeft, size: 18),
                ),
                IconButton(
                  tooltip: 'Page suivante',
                  onPressed: page >= pages - 1
                      ? null
                      : () => setState(() => _page = page + 1),
                  icon: const Icon(LucideIcons.chevronRight, size: 18),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.label,
    required this.numeric,
    required this.sorted,
    this.onTap,
  });

  final String label;
  final bool numeric;

  /// 1 croissant, -1 décroissant, 0 non trié.
  final int sorted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final text = Flexible(
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: numeric ? TextAlign.right : TextAlign.left,
        style: AmpereType.metaDesktop.copyWith(
          color: sorted != 0 ? c.ink : c.ink3,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final icon = onTap == null
        ? const SizedBox.shrink()
        : Icon(
            sorted == 0
                ? Icons.unfold_more_rounded
                : sorted > 0
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 13,
            color: sorted == 0 ? c.line : c.accent,
          );
    return Semantics(
      button: onTap != null,
      label:
          '$label${sorted == 0 ? '' : sorted > 0 ? ', tri croissant' : ', tri décroissant'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Row(
            mainAxisAlignment: numeric ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: numeric
                ? [icon, const SizedBox(width: 2), text]
                : [text, const SizedBox(width: 2), icon],
          ),
        ),
      ),
    );
  }
}

class _Cell<T> extends StatelessWidget {
  const _Cell({required this.col, required this.row});

  final TableCol<T> col;
  final T row;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    final custom = col.cell;
    final share = col.share?.call(row);
    final text = Text(
      col.text(row),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: col.numeric ? TextAlign.right : TextAlign.left,
      style: AmpereType.bodyDesktop.copyWith(
        color: c.ink,
        fontFeatures: col.numeric ? AmpereType.tabular : null,
      ),
    );
    final content = custom != null ? custom(context, row) : text;
    return Padding(
      padding: const EdgeInsets.only(right: Space.sm),
      child: share == null
          ? Align(
              alignment: col.numeric ? Alignment.centerRight : Alignment.centerLeft,
              child: content,
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: col.numeric
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                content,
                const SizedBox(height: 4),
                FractionallySizedBox(
                  widthFactor: 0.8,
                  child: MiniBar(share: share, height: 4),
                ),
              ],
            ),
    );
  }
}

/// Pastille d'état dans une cellule : texte + couleur (jamais la couleur seule).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.tone});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final c = AmpereColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 2),
      decoration: BoxDecoration(
        color: tone.background(c),
        borderRadius: BorderRadius.circular(AmpereGeometry.pillRadius),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AmpereType.metaDesktop.copyWith(
          color: tone.foreground(c),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
