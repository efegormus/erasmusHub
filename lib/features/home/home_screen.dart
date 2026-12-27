import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/post.dart';
import 'university_ratings.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/university.dart';
import '../../providers/university_provider.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import 'widgets/dropdown_filter_chip.dart';
import 'widgets/university_card.dart';

/// Home (screen 06): search and filter the forum-style university list.
/// The list comes from UniversityProvider (Firestore universities collection).
/// Search text and country run as Firestore queries; the city filter and
/// "Top rated" sort only rearrange the loaded list.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _search;
  String? _city;
  bool _topRated = false;

  @override
  void initState() {
    super.initState();
    // The provider outlives this screen, so start from its current search.
    _search = TextEditingController(
      text: context.read<UniversityProvider>().query,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Already filtered by search text and country in Firestore.
  List<University> get _loaded =>
      context.read<UniversityProvider>().universities;

  List<String> get _cities =>
      _loaded.map((u) => u.city).toSet().toList()..sort();

  List<University> _results(Map<String, double?> averages) {
    final results = _loaded
        .where((u) => _city == null || u.city == _city)
        .toList();
    if (_topRated) {
      // Universities without reviews go to the end.
      double score(University u) => averages[u.id] ?? -1;
      results.sort((a, b) => score(b).compareTo(score(a)));
    }
    return results;
  }

  void _selectCountry(String? country) {
    // Cities of the old country no longer apply.
    setState(() => _city = null);
    context.read<UniversityProvider>().setCountry(country);
  }

  void _setQuery(String text) {
    setState(() {});
    context.read<UniversityProvider>().setQuery(text);
  }

  void _clearQuery() {
    _search.clear();
    _setQuery('');
  }

  Future<void> _openUniversity(String id) async {
    // Drop search focus so the keyboard does not reopen on return.
    FocusManager.instance.primaryFocus?.unfocus();
    await context.push(AppRoutes.university(id));
    // Post counts and ratings may have changed (e.g. a new post).
    if (mounted) setState(() {});
  }

  Future<void> _openAddUniversity() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.push(AppRoutes.addUniversity);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = context.watch<AsyncSnapshot<List<Post>>>();
    final groups = <String, List<Post>>{};
    for (final post in snapshot.data ?? const <Post>[]) {
      (groups[post.universityId] ??= []).add(post);
    }
    final averages = groups.map(
      (id, posts) => MapEntry(id, overallAverageOf(posts)),
    );
    final available = snapshot.hasData;
    final universities = context.watch<UniversityProvider>();
    final results = _results(averages);
    final query = _search.text.trim();
    // Home has no AppBar to style the status bar, so without this Android
    // shows its grey default when the app starts here.
    final overlay = Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: SafeArea(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(child: _buildHeader()),
              ),
              // A new search keeps the previous list on screen with a thin bar,
              // so the list does not flash on every key press.
              if (universities.isLoading &&
                  universities.universities.isNotEmpty)
                const SliverToBoxAdapter(child: LinearProgressIndicator()),
              if (universities.isLoading && universities.universities.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: LoadingView(message: 'Loading universities…'),
                )
              else if (universities.error != null &&
                  universities.universities.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorView(
                    title: 'Could not load universities',
                    message: 'Check your connection and try again.',
                    onRetry: universities.retry,
                  ),
                )
              else if (results.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(
                    icon: Icons.search_off,
                    title: query.isEmpty
                        ? 'No universities found'
                        : 'No results for “$query”',
                    message:
                        'Check the spelling or add the university yourself.',
                    actionLabel: 'Add university',
                    onAction: _openAddUniversity,
                  ),
                )
              else ...[
                if (universities.error != null)
                  SliverToBoxAdapter(
                    child: _buildSavedListNotice(universities.retry),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  sliver: SliverList.separated(
                    itemCount: results.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final university = results[index];
                      return UniversityCard(
                        key: ValueKey(university.id),
                        university: university,
                        average: averages[university.id],
                        postCount: available
                            ? (groups[university.id]?.length ?? 0)
                            : null,
                        onTap: () => _openUniversity(university.id),
                      );
                    },
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.md),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The list below is the last one that was loaded.
  Widget _buildSavedListNotice(VoidCallback onRetry) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Could not refresh. Showing the last loaded universities.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );

  Widget _buildHeader() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Find your destination',
        style: AppTextStyles.heading.copyWith(
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onChanged: _setQuery,
        decoration: InputDecoration(
          hintText: 'Search university name',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: _clearQuery,
                ),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          DropdownFilterChip(
            label: 'Country',
            allLabel: 'All countries',
            value: context.watch<UniversityProvider>().country,
            options: {
              for (final u in context.watch<List<University>?>() ?? _loaded)
                u.country,
              ?context.read<UniversityProvider>().country,
            }.toList()..sort(),
            onChanged: _selectCountry,
          ),
          DropdownFilterChip(
            label: 'City',
            allLabel: 'All cities',
            value: _city,
            options: _cities,
            onChanged: (city) => setState(() => _city = city),
          ),
          FilterChip(
            label: const Text('Top rated'),
            selected: _topRated,
            onSelected: (selected) => setState(() => _topRated = selected),
          ),
        ],
      ),
    ],
  );
}
