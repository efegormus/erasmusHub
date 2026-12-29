import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../models/place.dart';
import '../../models/university.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/places_provider.dart';
import '../../services/link_launcher.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import 'add_place_screen.dart';
import 'place_card.dart';
import 'place_detail_screen.dart';
import 'place_error_message.dart';
import 'place_links.dart';

/// Places (10): places rated by students in the selected city, filtered by
/// category and sorted by newest or top rated (wireframe page 11). Tapping a
/// place opens its reviews. The list comes from PlacesProvider, which
/// listens to the Firestore places collection.
class PlacesScreen extends StatelessWidget {
  const PlacesScreen({super.key});

  Future<void> _addPlace(BuildContext context) async {
    final added = await context.push<Place>(AppRoutes.addPlace);
    // Show the list the new place was added to.
    if (added != null && context.mounted) {
      await context.read<PlacesProvider>().showCity(added.city);
    }
  }

  /// Opens the same form in edit mode on top of the tab bar.
  Future<void> _edit(BuildContext context, Place place) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => AddPlaceScreen(initial: place)),
      );

  /// Opens the place with all reviews, where anyone can add their own.
  Future<void> _open(BuildContext context, Place place) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => PlaceDetailScreen(place: place),
        ),
      );

  /// Opens the Google Maps link in the Maps app or the browser.
  Future<void> _openMap(BuildContext context, Uri uri) async {
    final opened = await context.read<LinkLauncher>().open(uri);
    if (!opened && context.mounted) {
      showAppSnackBar(
        context,
        message: 'Could not open Google Maps.',
        isError: true,
      );
    }
  }

  Future<void> _delete(BuildContext context, Place place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete place?'),
        content: Text(
          '${place.name} and all of its reviews will be removed for '
          'everyone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<PlacesProvider>().deletePlace(place);
      if (context.mounted) {
        showAppSnackBar(context, message: '${place.name} deleted');
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          message: placeErrorMessage(
            error,
            fallback: 'Could not delete ${place.name}. Please try again.',
          ),
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PlacesProvider>();
    // The city picker lists the host university cities from Firestore.
    final hosts = context.watch<List<University>?>();
    if (hosts == null) {
      return const Scaffold(body: LoadingView(message: 'Loading places…'));
    }
    final hostCities = {
      for (final u in hosts)
        if (u.city.isNotEmpty) u.city,
    };
    // Without a host list (it could not be loaded) keep the saved city.
    final cities = hostCities.isEmpty
        ? [?provider.city]
        : (hostCities.toList()..sort());
    if (cities.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Places')),
        body: const EmptyView(
          icon: Icons.place,
          message: 'No university cities available yet.',
        ),
      );
    }
    final city = provider.city;
    if (city == null || !cities.contains(city)) {
      // First visit, or the saved city no longer exists: start with the
      // first city once this frame is built. Wait for the saved filter first,
      // so it is not replaced before it has been read.
      if (provider.isFilterRestored) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => provider.setCity(cities.first),
        );
      }
      return const Scaffold(body: LoadingView(message: 'Loading places…'));
    }
    final visible = provider.visiblePlaces;
    final isOnline = context.watch<ConnectivityProvider>().isOnline;
    final showList = !provider.isLoading && provider.error == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Places')),
      floatingActionButton: showList && visible.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => _addPlace(context),
              icon: const Icon(Icons.add),
              label: const Text('Add place'),
            )
          : null,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Filters(provider: provider, city: city, cities: cities),
            ),
            if (provider.isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: LoadingView(message: 'Loading places…'),
              )
            else if (provider.error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  title: 'Could not load places',
                  message: 'Check your connection and try again.',
                  onRetry: provider.retry,
                ),
              )
            else if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: Icons.place,
                  // Offline the list only has what this device saved before,
                  // so do not claim that the city has no places.
                  message: !isOnline && provider.places.isEmpty
                      ? 'No places saved on this device for $city. '
                            'Connect to the internet to load them.'
                      : provider.category == null
                      ? 'No places rated in $city yet.'
                      : 'No ${provider.category!.label} places rated in '
                            '$city yet.',
                  actionLabel: 'Add place',
                  onAction: () => _addPlace(context),
                ),
              )
            else
              SliverPadding(
                // Bottom space keeps the last card clear of the button.
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  96,
                ),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, i) {
                    final place = visible[i];
                    final mapsUri = googleMapsUri(place.mapsUrl);
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: PlaceCard(
                          key: ValueKey(place.id),
                          place: place,
                          onTap: () => _open(context, place),
                          // Only the student who added a place can delete it.
                          onRemove:
                              provider.canDelete(place) &&
                                  !provider.isDeleting(place)
                              ? () => _delete(context, place)
                              : null,
                          onEdit: provider.canEdit(place)
                              ? () => _edit(context, place)
                              : null,
                          onOpenMap: mapsUri == null
                              ? null
                              : () => _openMap(context, mapsUri),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.provider,
    required this.city,
    required this.cities,
  });
  final PlacesProvider provider;
  final String city;
  final List<String> cities;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey(city),
            initialValue: city,
            isExpanded: true,
            // The closed field has one line; show that a long name continues.
            selectedItemBuilder: (context) => [
              for (final c in cities)
                Text(c, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
            decoration: InputDecoration(
              labelText: 'City',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: [
              for (final c in cities)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (city) {
              if (city != null) provider.setCity(city);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _chip('All', null),
              for (final c in PlaceCategory.values) _chip(c.label, c),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<PlaceSort>(
              showSelectedIcon: false,
              segments: [
                for (final s in PlaceSort.values)
                  ButtonSegment(
                    value: s,
                    label: Text(s.label),
                    icon: Icon(
                      s == PlaceSort.topRated
                          ? Icons.star_outline
                          : Icons.schedule,
                    ),
                  ),
              ],
              selected: {provider.sort},
              onSelectionChanged: (value) => provider.setSort(value.single),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, PlaceCategory? value) => ChoiceChip(
    label: Text(label),
    selected: provider.category == value,
    showCheckmark: false,
    onSelected: (_) => provider.setCategory(value),
  );
}
