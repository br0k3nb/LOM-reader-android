import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'design.dart';
import 'library_store.dart';
import 'models.dart';

class ChapterList extends StatefulWidget {
  const ChapterList({
    super.key,
    required this.library,
    required this.edition,
    required this.onOpen,
    this.currentSlug,
  });
  final LibraryStore library;
  final Edition edition;
  final Future<void> Function(Chapter) onOpen;
  final int? currentSlug;
  @override
  State<ChapterList> createState() => _ChapterListState();
}

class _ChapterListState extends State<ChapterList> {
  final TextEditingController _controller = TextEditingController();
  String query = '';
  String? category;
  bool fullText = false;
  bool descending = false;
  bool searching = false;
  int searchGeneration = 0;
  late List<Chapter> matches;
  late final List<String> volumes;

  @override
  void initState() {
    super.initState();
    matches = widget.edition.chapters;
    volumes = widget.edition.chapters.map((c) => c.category).toSet().toList();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final generation = ++searchGeneration;
    setState(() => searching = true);
    try {
      final result = await widget.library.search(
        widget.edition,
        query,
        fullText: fullText,
      );
      if (mounted && generation == searchGeneration) {
        setState(() {
          matches = result;
          searching = false;
        });
      }
    } catch (e) {
      if (mounted && generation == searchGeneration) {
        setState(() => searching = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  void _clearSearch() {
    _controller.clear();
    query = '';
    _search();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = category == null
        ? matches
        : matches.where((c) => c.category == category).toList();
    final shown = descending ? filtered.reversed.toList() : filtered;
    final offlineReady = widget.library.status(widget.edition).complete;
    final currentChapter = widget.currentSlug != null
        ? widget.edition.chapter(widget.currentSlug!)
        : null;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.edition.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: serifStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.edition.language,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted, fontSize: 11.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: descending
                ? 'Showing newest first — switch to oldest'
                : 'Showing oldest first — switch to newest',
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => descending = !descending);
            },
            icon: Icon(
              descending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 20,
              color: descending ? gold : muted,
            ),
          ),
          const SizedBox(width: 6),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: strokeSubtle),
        ),
      ),
      body: ResponsiveCenter(
        child: Column(
          children: [
            MotionEntry(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    hintText: 'Chapter number, title, or phrase',
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: _clearSearch,
                            icon: const Icon(Icons.close_rounded, size: 19),
                          ),
                  ),
                  onChanged: (text) {
                    query = text;
                    if (!fullText) {
                      _search();
                    } else {
                      setState(() {});
                    }
                  },
                  onSubmitted: (_) => _search(),
                ),
              ),
            ),
            // Horizontal volume filter pills.
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _volumePill('All volumes', category == null, () {
                    HapticFeedback.selectionClick();
                    setState(() => category = null);
                  }),
                  for (final v in volumes)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _volumePill(v, category == v, () {
                        HapticFeedback.selectionClick();
                        setState(() => category = v);
                      }),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(color: strokeSubtle),
                    ),
                    child: Text(
                      '${shown.length} chapters',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                  if (currentChapter != null) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => widget.onOpen(currentChapter),
                      borderRadius: BorderRadius.circular(50),
                      child: StatusPill(
                        'Ch. ${currentChapter.slug}',
                        icon: Icons.play_arrow_rounded,
                        color: gold,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Tooltip(
                    message: offlineReady
                        ? 'Search downloaded chapter text'
                        : 'Download this edition to search its full text',
                    child: FilterChip(
                      label: const Text('Full text'),
                      selected: fullText,
                      visualDensity: VisualDensity.compact,
                      onSelected: offlineReady
                          ? (value) {
                              HapticFeedback.selectionClick();
                              setState(() => fullText = value);
                              _search();
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            if (fullText)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    onPressed: _search,
                    icon: const Icon(Icons.manage_search_rounded, size: 18),
                    label: const Text('Search downloaded text'),
                  ),
                ),
              ),
            if (searching) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const IconCapsule(
                              Icons.search_off_rounded,
                              size: 52,
                              iconSize: 24,
                              color: muted,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'No chapters found',
                              style: serifStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Try another keyword or clear your volume filter.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: muted, fontSize: 12.5),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  category = null;
                                  fullText = false;
                                });
                                _clearSearch();
                              },
                              child: const Text('Reset filters'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final c = shown[index];
                        final current = c.slug == widget.currentSlug;
                        return _chapterRow(c, current);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _volumePill(String label, bool selected, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(50),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? gold.withValues(alpha: .16) : panel,
            borderRadius: BorderRadius.circular(50),
            border: Border.all(
              color: selected ? gold.withValues(alpha: .48) : strokeSubtle,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? gold : muted,
            ),
          ),
        ),
      );

  Widget _chapterRow(Chapter c, bool current) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => widget.onOpen(c),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: current ? panelElevated : panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: current ? gold.withValues(alpha: .45) : strokeSubtle,
          ),
        ),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 46),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: current ? gold : surfaceRecessed,
                borderRadius: BorderRadius.circular(11),
                border: current ? null : Border.all(color: strokeSubtle),
              ),
              child: Text(
                '${c.slug}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: current ? ink : gold,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                      color: inkText,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    c.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (current)
              const StatusPill(
                'Reading',
                icon: Icons.auto_stories_rounded,
                color: gold,
              )
            else
              const Icon(Icons.chevron_right_rounded, size: 19, color: dimText),
          ],
        ),
      ),
    ),
  );
}
