import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../services/cinema_api.dart';
import 'cinema_models.dart';

const Color _bg = Color(0xFF0B1018);
const Color _panel = Color(0xFF121B27);
const Color _panel2 = Color(0xFF172332);
const Color _line = Color(0xFF263445);
const Color _mint = Color(0xFF20E6B2);
const Color _text = Color(0xFFF4F7FA);
const Color _muted = Color(0xFF8D9AAA);
const String _providerHost = 'media.cloudwavee.org';

class CinemaCatalogScreen extends StatefulWidget {
  const CinemaCatalogScreen({
    super.key,
    this.initialType = CinemaMediaType.movie,
  });

  final CinemaMediaType initialType;

  @override
  State<CinemaCatalogScreen> createState() => _CinemaCatalogScreenState();
}

class _CinemaCatalogScreenState extends State<CinemaCatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  CinemaMediaType _type = CinemaMediaType.movie;
  List<CinemaMediaItem> _items = const [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _loadFirstPage();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage({bool clearQuery = false}) async {
    if (clearQuery) {
      _query = '';
      _searchController.clear();
    }
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _items = const [];
      _page = 1;
      _hasMore = false;
    });
    try {
      if (_query.isNotEmpty) {
        final results = await CinemaApi.instance.search(_query);
        if (!mounted) return;
        setState(() {
          _items = results.where((item) => item.type == _type).toList();
          _loading = false;
          _hasMore = false;
        });
        return;
      }
      final result = await CinemaApi.instance.catalog(type: _type, page: 1);
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _hasMore = result.hasMore;
        _page = 1;
        _loading = false;
      });
    } on CinemaApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'حدث خطأ غير متوقع أثناء تحميل المكتبة.';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || !_hasMore || _query.isNotEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final result = await CinemaApi.instance.catalog(type: _type, page: nextPage);
      if (!mounted) return;
      final knownIds = _items.map((item) => item.id).toSet();
      setState(() {
        _items = [
          ..._items,
          ...result.items.where((item) => !knownIds.contains(item.id)),
        ];
        _page = nextPage;
        _hasMore = result.hasMore;
        _loadingMore = false;
      });
    } on CinemaApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل الصفحة التالية.';
        _loadingMore = false;
      });
    }
  }

  Future<void> _submitSearch() async {
    final query = _searchController.text.trim();
    if (query.length < 2) {
      setState(() => _error = 'اكتب حرفين على الأقل للبحث.');
      return;
    }
    _query = query;
    await _loadFirstPage();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        title: const Text(
          'عالم الترفيه',
          style: TextStyle(color: _text, fontWeight: FontWeight.w900, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث المكتبة',
            onPressed: _loadFirstPage,
            icon: const Icon(LucideIcons.refreshCw, color: _mint, size: 19),
          ),
        ],
      ),
      body: Column(
        children: [
          _CinemaHero(type: _type),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submitSearch(),
              style: const TextStyle(color: _text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'ابحث عن فيلم أو مسلسل...',
                prefixIcon: const Icon(LucideIcons.search, color: _muted, size: 19),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'إلغاء البحث',
                        onPressed: () => _loadFirstPage(clearQuery: true),
                        icon: const Icon(LucideIcons.x, color: _muted, size: 18),
                      )
                    : IconButton(
                        tooltip: 'بحث',
                        onPressed: _submitSearch,
                        icon: const Icon(LucideIcons.arrowLeft, color: _mint, size: 18),
                      ),
                filled: true,
                fillColor: _panel,
                hintStyle: const TextStyle(color: _muted, fontSize: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: _line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: _line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: _mint),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: CinemaMediaType.values.map((type) {
                final selected = _type == type;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(end: type == CinemaMediaType.movie ? 6 : 0),
                    child: Material(
                      color: selected ? _mint.withValues(alpha: .13) : _panel,
                      borderRadius: BorderRadius.circular(13),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: selected
                            ? null
                            : () {
                                setState(() => _type = type);
                                _loadFirstPage();
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: selected ? _mint.withValues(alpha: .5) : _line),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                type == CinemaMediaType.movie ? LucideIcons.clapperboard : LucideIcons.tv,
                                size: 16,
                                color: selected ? _mint : _muted,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                type.label,
                                style: TextStyle(
                                  color: selected ? _mint : _muted,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: _mint,
              backgroundColor: _panel,
              onRefresh: _loadFirstPage,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _query.isEmpty ? 'تصفح ${_type.label}' : 'نتائج البحث',
                          style: const TextStyle(color: _text, fontSize: 17, fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (!_loading && _items.isNotEmpty)
                        Text('${_items.length} عنوان', style: const TextStyle(color: _muted, fontSize: 10)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const _CinemaState(
                      icon: LucideIcons.loaderCircle,
                      title: 'جاري تحميل المكتبة',
                      subtitle: 'يتم جلب العناوين والصور من مصدر البيانات.',
                      loading: true,
                    )
                  else if (_error != null && _items.isEmpty)
                    _CinemaState(
                      icon: LucideIcons.serverOff,
                      title: 'المكتبة غير متاحة حالياً',
                      subtitle: _error!,
                      actionLabel: 'إعادة المحاولة',
                      onAction: _loadFirstPage,
                    )
                  else if (_items.isEmpty)
                    _CinemaState(
                      icon: LucideIcons.clapperboard,
                      title: 'لا توجد عناوين لعرضها',
                      subtitle: _query.isEmpty
                          ? 'لم تصل عناوين في هذه الصفحة. اسحب للأسفل للتحديث.'
                          : 'لم نعثر على نتائج مطابقة. جرّب اسماً آخر.',
                    )
                  else ...[
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(_error!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
                      ),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _items.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 13,
                        childAspectRatio: .56,
                      ),
                      itemBuilder: (context, index) => _MediaPosterCard(
                        item: _items[index],
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => CinemaDetailsScreen(item: _items[index])),
                        ),
                      ),
                    ),
                    if (_hasMore && _query.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: OutlinedButton.icon(
                          onPressed: _loadingMore ? null : _loadMore,
                          icon: _loadingMore
                              ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: _mint))
                              : const Icon(LucideIcons.chevronDown, size: 17),
                          label: Text(_loadingMore ? 'جاري التحميل...' : 'تحميل المزيد'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _mint,
                            side: const BorderSide(color: _line),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CinemaHero extends StatelessWidget {
  const _CinemaHero({required this.type});
  final CinemaMediaType type;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF17433D), Color(0xFF172A3B), Color(0xFF121B27)],
          ),
          border: Border.all(color: _mint.withValues(alpha: .25)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('شاهد ما تحب', style: TextStyle(color: _text, fontSize: 19, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 5),
                  Text(
                    type == CinemaMediaType.movie
                        ? 'اكتشف أفلاماً جديدة وتصفح تفاصيلها.'
                        : 'تابع المسلسلات ومواسمها وحلقاتها.',
                    style: const TextStyle(color: Color(0xFFB9C9D2), fontSize: 11, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: _mint.withValues(alpha: .2)),
              ),
              child: Icon(
                type == CinemaMediaType.movie ? LucideIcons.film : LucideIcons.tv,
                color: _mint,
                size: 27,
              ),
            ),
          ],
        ),
      );
}

class _MediaPosterCard extends StatelessWidget {
  const _MediaPosterCard({required this.item, required this.onTap});
  final CinemaMediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: _panel,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (item.hasPoster)
                      CachedNetworkImage(
                        imageUrl: item.posterUrl,
                        fit: BoxFit.cover,
                        fadeInDuration: const Duration(milliseconds: 160),
                        placeholder: (_, __) => const _PosterFallback(),
                        errorWidget: (_, __, ___) => const _PosterFallback(),
                      )
                    else
                      const _PosterFallback(),
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          item.type == CinemaMediaType.movie ? 'فيلم' : 'مسلسل',
                          style: const TextStyle(color: _text, fontSize: 9, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (item.rating != null)
                      Positioned(
                        bottom: 7,
                        left: 7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .72), borderRadius: BorderRadius.circular(7)),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.star, color: Color(0xFFFFC857), size: 10),
                              const SizedBox(width: 3),
                              Text(item.rating!.toStringAsFixed(1), style: const TextStyle(color: _text, fontSize: 9, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _text, fontSize: 11, height: 1.35, fontWeight: FontWeight.w800),
                    ),
                    if (item.year.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(item.year, style: const TextStyle(color: _muted, fontSize: 9)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback();
  @override
  Widget build(BuildContext context) => Container(
        color: _panel2,
        alignment: Alignment.center,
        child: const Icon(LucideIcons.clapperboard, color: _muted, size: 34),
      );
}

class CinemaDetailsScreen extends StatefulWidget {
  const CinemaDetailsScreen({super.key, required this.item});
  final CinemaMediaItem item;

  @override
  State<CinemaDetailsScreen> createState() => _CinemaDetailsScreenState();
}

class _CinemaDetailsScreenState extends State<CinemaDetailsScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadDetails();
  }

  Future<Map<String, dynamic>> _loadDetails() {
    return widget.item.type == CinemaMediaType.movie
        ? CinemaApi.instance.movieDetails(widget.item.id)
        : CinemaApi.instance.seriesDetails(widget.item.id);
  }

  void _retry() => setState(() => _future = _loadDetails());

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          title: Text(widget.item.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _text, fontSize: 15, fontWeight: FontWeight.w800)),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            final raw = snapshot.data ?? widget.item.raw;
            final details = snapshot.hasData
                ? CinemaMediaItem.fromJson(raw, type: widget.item.type)
                : widget.item;
            final embed = _firstEmbed(raw) ?? details.embedUrl.ifEmpty(widget.item.embedUrl);
            final seasons = _extractSeasons(raw);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                _DetailsHero(item: details),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: LinearProgressIndicator(color: _mint, backgroundColor: _line, minHeight: 2),
                  ),
                if (snapshot.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _InlineNotice(
                      text: 'تعذر جلب التفاصيل الكاملة. نعرض البيانات المتوفرة من قائمة المكتبة.',
                      action: _retry,
                    ),
                  ),
                if (details.overview.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text('القصة', style: TextStyle(color: _text, fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 7),
                  Text(details.overview, style: const TextStyle(color: _muted, fontSize: 12, height: 1.8)),
                ],
                if (widget.item.type == CinemaMediaType.movie) ...[
                  const SizedBox(height: 20),
                  _PrimaryAction(
                    label: 'مشاهدة الفيلم',
                    enabled: _validEmbed(embed),
                    onTap: () => _openPlayer(context, embed, details.title),
                  ),
                ] else ...[
                  const SizedBox(height: 20),
                  const Text('المواسم والحلقات', style: TextStyle(color: _text, fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  if (seasons.isEmpty)
                    const _CinemaState(
                      icon: LucideIcons.tv,
                      title: 'لا توجد حلقات ظاهرة',
                      subtitle: 'لم يرجع مصدر البيانات قائمة المواسم في تفاصيل هذا المسلسل.',
                    )
                  else
                    ...seasons.map((season) => _SeasonCard(
                          season: season,
                          onEpisodeTap: (episode) => _openEpisode(context, episode),
                        )),
                ],
                const SizedBox(height: 18),
                const Text(
                  'يظهر التشغيل فقط عندما يرجع المصدر رابط Embed صالحاً ومسموحاً به لهذا التطبيق.',
                  style: TextStyle(color: _muted, fontSize: 10, height: 1.7),
                ),
              ],
            );
          },
        ),
      );

  Future<void> _openEpisode(BuildContext context, Map<String, dynamic> episode) async {
    final directEmbed = _firstEmbed(episode);
    if (_validEmbed(directEmbed)) {
      _openPlayer(context, directEmbed!, episode['title']?.toString() ?? 'مشاهدة الحلقة');
      return;
    }
    final season = _toInt(episode['season_number'] ?? episode['season'] ?? episode['_season']) ?? 1;
    final number = _toInt(episode['episode_number'] ?? episode['episode'] ?? episode['number']) ?? 0;
    if (number < 1) {
      _show('رقم الحلقة غير متوفر في بيانات المصدر.');
      return;
    }
    try {
      final response = await CinemaApi.instance.episodeDetails(
        seriesId: widget.item.id,
        season: season,
        episode: number,
      );
      if (!mounted) return;
      final embed = _firstEmbed(response);
      if (_validEmbed(embed)) {
        _openPlayer(context, embed!, episode['title']?.toString() ?? 'مشاهدة الحلقة');
      } else {
        _show('لم يرجع المصدر رابط Embed صالحاً لهذه الحلقة.');
      }
    } on CinemaApiException catch (error) {
      _show(error.message);
    }
  }

  void _openPlayer(BuildContext context, String? rawUrl, String title) {
    final uri = rawUrl == null ? null : Uri.tryParse(rawUrl);
    if (uri == null || !_validEmbed(rawUrl)) {
      _show('رابط التشغيل غير صالح أو غير متاح.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CinemaEmbedPlayerScreen(uri: uri, title: title)),
    );
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _DetailsHero extends StatelessWidget {
  const _DetailsHero({required this.item});
  final CinemaMediaItem item;

  @override
  Widget build(BuildContext context) => Container(
        height: 215,
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: _line),
          image: item.backdropUrl.isNotEmpty
              ? DecorationImage(image: CachedNetworkImageProvider(item.backdropUrl), fit: BoxFit.cover, opacity: .26)
              : null,
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(13),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 124,
                  height: 184,
                  child: item.posterUrl.isEmpty
                      ? const _PosterFallback()
                      : CachedNetworkImage(
                          imageUrl: item.posterUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => const _PosterFallback(),
                        ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 16, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(item.title, maxLines: 4, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _text, fontSize: 16, height: 1.45, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MetaPill(label: item.type == CinemaMediaType.movie ? 'فيلم' : 'مسلسل'),
                        if (item.year.isNotEmpty) _MetaPill(label: item.year),
                        if (item.rating != null) _MetaPill(label: '★ ${item.rating!.toStringAsFixed(1)}'),
                      ],
                    ),
                    const SizedBox(height: 9),
                    const Row(
                      children: [
                        Icon(LucideIcons.shieldCheck, color: _mint, size: 14),
                        SizedBox(width: 5),
                        Flexible(child: Text('مكتبة DFISH LIVE', style: TextStyle(color: _muted, fontSize: 10))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .25), borderRadius: BorderRadius.circular(7), border: Border.all(color: _line)),
        child: Text(label, style: const TextStyle(color: _mint, fontSize: 9, fontWeight: FontWeight.w800)),
      );
}

class _SeasonCard extends StatelessWidget {
  const _SeasonCard({required this.season, required this.onEpisodeTap});
  final _CinemaSeason season;
  final ValueChanged<Map<String, dynamic>> onEpisodeTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 9),
        decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(15), border: Border.all(color: _line)),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            iconColor: _mint,
            collapsedIconColor: _muted,
            title: Text(season.title, style: const TextStyle(color: _text, fontSize: 13, fontWeight: FontWeight.w800)),
            subtitle: Text('${season.episodes.length} حلقة', style: const TextStyle(color: _muted, fontSize: 10)),
            children: season.episodes.map((episode) {
              final title = episode['title']?.toString().trim();
              final number = episode['episode_number'] ?? episode['episode'] ?? episode['number'];
              return ListTile(
                dense: true,
                leading: const Icon(LucideIcons.playCircle, color: _mint, size: 19),
                title: Text(
                  title?.isNotEmpty == true ? title! : 'الحلقة ${number ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _text, fontSize: 11, fontWeight: FontWeight.w700),
                ),
                trailing: const Icon(LucideIcons.chevronLeft, color: _muted, size: 17),
                onTap: () => onEpisodeTap(episode),
              );
            }).toList(),
          ),
        ),
      );
}

class _CinemaSeason {
  const _CinemaSeason({required this.title, required this.episodes});
  final String title;
  final List<Map<String, dynamic>> episodes;
}

List<_CinemaSeason> _extractSeasons(Map<String, dynamic> raw) {
  dynamic root = raw['series'] ?? raw['data'] ?? raw['result'] ?? raw;
  if (root is! Map) root = raw;
  final map = Map<String, dynamic>.from(root as Map);
  final seasons = map['seasons'];
  if (seasons is List) {
    final result = <_CinemaSeason>[];
    for (var index = 0; index < seasons.length; index++) {
      final value = seasons[index];
      if (value is! Map) continue;
      final season = Map<String, dynamic>.from(value);
      final number = season['season_number'] ?? season['season'] ?? season['number'] ?? index + 1;
      final rawEpisodes = season['episodes'] ?? season['items'];
      final episodes = rawEpisodes is List
          ? rawEpisodes.whereType<Map>().map((e) => Map<String, dynamic>.from(e)..['_season'] = number).toList()
          : <Map<String, dynamic>>[];
      result.add(_CinemaSeason(title: 'الموسم $number', episodes: episodes));
    }
    return result;
  }
  final episodes = map['episodes'];
  if (episodes is List) {
    final grouped = <int, List<Map<String, dynamic>>>{};
    for (final value in episodes.whereType<Map>()) {
      final episode = Map<String, dynamic>.from(value);
      final season = _toInt(episode['season_number'] ?? episode['season']) ?? 1;
      grouped.putIfAbsent(season, () => []).add(episode..['_season'] = season);
    }
    return grouped.entries
        .map((entry) => _CinemaSeason(title: 'الموسم ${entry.key}', episodes: entry.value))
        .toList()
      ..sort((a, b) => a.title.compareTo(b.title));
  }
  return const [];
}

String? _firstEmbed(Map<String, dynamic> raw) {
  dynamic source = raw;
  for (var depth = 0; depth < 3; depth++) {
    if (source is! Map) break;
    final map = Map<String, dynamic>.from(source);
    for (final key in const ['embed', 'embed_url', 'embedUrl', 'player_url', 'playerUrl']) {
      final value = map[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    source = map['item'] ?? map['movie'] ?? map['series'] ?? map['episode'] ?? map['data'] ?? map['result'];
  }
  return null;
}

bool _validEmbed(String? value) {
  if (value == null || value.isEmpty) return false;
  final uri = Uri.tryParse(value);
  return uri != null && uri.scheme == 'https' && uri.host.toLowerCase() == _providerHost && uri.path.startsWith('/e/');
}

int? _toInt(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');

extension _StringFallback on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}

class CinemaEmbedPlayerScreen extends StatefulWidget {
  const CinemaEmbedPlayerScreen({super.key, required this.uri, required this.title});
  final Uri uri;
  final String title;

  @override
  State<CinemaEmbedPlayerScreen> createState() => _CinemaEmbedPlayerScreenState();
}

class _CinemaEmbedPlayerScreenState extends State<CinemaEmbedPlayerScreen> {
  late final WebViewController _controller;
  int _progress = 0;
  String? _error;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _controller.setBackgroundColor(Colors.black);
      if (_controller.platform is AndroidWebViewController) {
        final android = _controller.platform as AndroidWebViewController;
        await android.setMediaPlaybackRequiresUserGesture(false);
        await android.setMixedContentMode(MixedContentMode.neverAllow);
        final cookies = WebViewCookieManager();
        if (cookies.platform is AndroidWebViewCookieManager) {
          await (cookies.platform as AndroidWebViewCookieManager).setAcceptThirdPartyCookies(android, true);
        }
      }
      await _controller.setNavigationDelegate(NavigationDelegate(
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onPageStarted: (_) {
          if (mounted) setState(() { _error = null; _loaded = false; _progress = 0; });
        },
        onPageFinished: (_) {
          if (mounted) setState(() { _loaded = true; _progress = 100; });
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            setState(() => _error = error.description);
          }
        },
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          if (uri == null) return NavigationDecision.prevent;
          return uri.scheme == 'https' || (uri.scheme == 'about' && uri.path == 'blank')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ));
      await _controller.loadRequest(widget.uri);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _reload() async {
    setState(() { _error = null; _loaded = false; _progress = 0; });
    try {
      await _controller.reload();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: _bg,
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _text, fontSize: 14, fontWeight: FontWeight.w800)),
          actions: [
            IconButton(tooltip: 'إعادة تحميل المشغل', onPressed: _reload,
                icon: const Icon(LucideIcons.refreshCw, color: _mint, size: 19)),
          ],
        ),
        body: Column(
          children: [
            if (!_loaded) LinearProgressIndicator(value: _progress == 0 ? null : _progress / 100, minHeight: 2, color: _mint, backgroundColor: _line),
            if (_error != null)
              Container(
                width: double.infinity,
                color: const Color(0xFF3B2B1B),
                padding: const EdgeInsets.all(11),
                child: Text(
                  'تعذر تحميل المشغل: $_error\nإذا ظهر رفض للنطاق، اطلب من CloudWave اعتماد تشغيل Android WebView أو تزويدك بطريقة رسمية للتطبيق.',
                  style: const TextStyle(color: Color(0xFFFFD7A0), fontSize: 10, height: 1.6),
                ),
              ),
            Expanded(child: WebViewWidget(controller: _controller)),
          ],
        ),
      );
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({required this.label, required this.enabled, required this.onTap});
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: enabled ? onTap : null,
          icon: const Icon(LucideIcons.play, size: 18),
          label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900)),
          style: FilledButton.styleFrom(
            backgroundColor: _mint,
            foregroundColor: const Color(0xFF06231D),
            disabledBackgroundColor: _panel2,
            disabledForegroundColor: _muted,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.text, this.action});
  final String text;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: _line)),
        child: Row(
          children: [
            const Icon(LucideIcons.info, color: _mint, size: 18),
            const SizedBox(width: 9),
            Expanded(child: Text(text, style: const TextStyle(color: _muted, fontSize: 10, height: 1.5))),
            if (action != null) IconButton(onPressed: action, icon: const Icon(LucideIcons.refreshCw, color: _mint, size: 17)),
          ],
        ),
      );
}

class _CinemaState extends StatelessWidget {
  const _CinemaState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.loading = false,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool loading;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
        decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(17), border: Border.all(color: _line)),
        child: Column(
          children: [
            if (loading)
              const SizedBox(width: 27, height: 27, child: CircularProgressIndicator(strokeWidth: 2.5, color: _mint))
            else
              Icon(icon, color: _mint, size: 30),
            const SizedBox(height: 11),
            Text(title, style: const TextStyle(color: _text, fontWeight: FontWeight.w900, fontSize: 13)),
            const SizedBox(height: 5),
            Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 10, height: 1.7)),
            if (onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onAction,
                icon: const Icon(LucideIcons.refreshCw, size: 15),
                label: Text(actionLabel ?? 'إعادة المحاولة'),
                style: OutlinedButton.styleFrom(foregroundColor: _mint, side: const BorderSide(color: _line)),
              ),
            ],
          ],
        ),
      );
}
