import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/place.dart';
import '../../models/university.dart';
import '../../providers/places_provider.dart';
import '../../providers/profile_provider.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/star_rating.dart';
import 'place_error_message.dart';
import 'place_links.dart';

/// Add place (11): name, city, category, star rating and an optional
/// comment, with inline errors and a "Place added" dialog (wireframe page 12).
/// Optional Google Maps link; students do not add photos. The rating and
/// comment become the creator's review. With [initial] the same form edits
/// the details of the student's own place; the rating and comment are then
/// changed through the review on the place's page.
class AddPlaceScreen extends StatefulWidget {
  const AddPlaceScreen({super.key, this.initial});

  /// The place being edited; null when adding a new one.
  final Place? initial;

  @override
  State<AddPlaceScreen> createState() => _AddPlaceScreenState();
}

class _AddPlaceScreenState extends State<AddPlaceScreen> {
  /// The longest name the security rules accept.
  static const _nameMaxLength = 100;

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _comment = TextEditingController();
  final _maps = TextEditingController();
  String? _city;
  PlaceCategory? _category;
  int _rating = 0;
  bool _saving = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final place = widget.initial;
    if (place != null) {
      _name.text = place.name;
      _maps.text = place.mapsUrl ?? '';
      _city = place.city;
      _category = place.category;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _comment.dispose();
    _maps.dispose();
    super.dispose();
  }

  static String? _validateName(String? value) {
    // Counted like the saved name: trimmed.
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'Place name is required.';
    return name.length > _nameMaxLength
        ? 'Use at most $_nameMaxLength characters.'
        : null;
  }

  void _close([Place? added]) {
    if (_editing) {
      // Edit is opened with Navigator.push from the Places list.
      Navigator.of(context).pop();
    } else if (context.canPop()) {
      context.pop(added);
    } else {
      context.go(AppRoutes.places);
    }
  }

  /// Writes the place to Firestore through PlacesProvider. The Places list
  /// updates by itself from the Firestore stream.
  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (_editing) return _saveChanges();
    setState(() => _saving = true);
    final places = context.read<PlacesProvider>();
    final addedBy = context.read<ProfileProvider>().profile?.name ?? '';
    final String id;
    try {
      id = await places.addPlace(
        name: _name.text,
        city: _city!,
        category: _category!,
        rating: _rating,
        addedBy: addedBy,
        comment: _comment.text,
        mapsUrl: _maps.text,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showAppSnackBar(
          context,
          message: placeErrorMessage(
            error,
            fallback: 'Could not save the place. Please try again.',
          ),
          isError: true,
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    final place = Place(
      id: id,
      name: _name.text.trim(),
      city: _city!,
      category: _category!,
      ratingCount: 1,
      ratingTotal: _rating,
      addedBy: addedBy,
    );
    showAppSnackBar(context, message: '${place.name} saved');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Place added'),
        content: Text('Thanks! Your rating is now on the ${place.city} list.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (mounted) _close(place);
  }

  /// Edit mode: saves the changes through PlacesProvider and goes back to
  /// the list, which updates from the Firestore stream.
  Future<void> _saveChanges() async {
    setState(() => _saving = true);
    try {
      await context.read<PlacesProvider>().updatePlace(
        widget.initial!,
        name: _name.text,
        city: _city!,
        category: _category!,
        mapsUrl: _maps.text,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showAppSnackBar(
          context,
          message: placeErrorMessage(
            error,
            fallback: 'Could not save your changes. Please try again.',
          ),
          isError: true,
        );
      }
      return;
    }
    if (!mounted) return;
    showAppSnackBar(context, message: 'Changes saved');
    _close();
  }

  InputDecoration _dropdownDecoration(String hint) => InputDecoration(
    hintText: hint,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) {
    // Cities come from the host universities in Firestore.
    final hosts = context.watch<List<University>?>();
    if (hosts == null) return const Scaffold(body: LoadingView());
    final cities = {
      for (final u in hosts)
        if (u.city.isNotEmpty) u.city,
      ?_city,
    }.toList()..sort();
    final errorStyle = TextStyle(
      color: Theme.of(context).colorScheme.error,
      fontSize: 12,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit place' : 'Add place'),
        automaticallyImplyLeading: false,
        leading: BackButton(onPressed: _close),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      label: 'Place name',
                      hintText: 'e.g. Dok Coffee',
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      validator: _validateName,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('City', style: AppTextStyles.label),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _city,
                      isExpanded: true,
                      decoration: _dropdownDecoration('Select city'),
                      items: [
                        for (final city in cities)
                          DropdownMenuItem(value: city, child: Text(city)),
                      ],
                      onChanged: (value) => setState(() => _city = value),
                      validator: (value) =>
                          value == null ? 'Choose a city.' : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Category', style: AppTextStyles.label),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<PlaceCategory>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: _dropdownDecoration('Café, Food, Sights…'),
                      items: [
                        for (final c in PlaceCategory.values)
                          DropdownMenuItem(value: c, child: Text(c.label)),
                      ],
                      onChanged: (value) => setState(() => _category = value),
                      validator: (value) =>
                          value == null ? 'Choose a category.' : null,
                    ),
                    if (_editing) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'To change your rating or comment, open the place '
                        'and tap "Edit your review".',
                        style: AppTextStyles.label.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (!_editing) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text('Your rating', style: AppTextStyles.label),
                      FormField<int>(
                        validator: (_) =>
                            _rating == 0 ? 'Give 1 to 5 stars.' : null,
                        builder: (field) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StarRating(
                              value: _rating.toDouble(),
                              size: 28,
                              onChanged: (value) {
                                setState(() => _rating = value);
                                field.didChange(value);
                              },
                            ),
                            if (field.hasError)
                              Text(field.errorText!, style: errorStyle),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Comment (optional)',
                        hintText: 'What did you like?',
                        controller: _comment,
                        maxLines: 3,
                        validator: (value) =>
                            (value ?? '').trim().length >
                                PlaceReview.maxCommentLength
                            ? 'Keep the comment under '
                                  '${PlaceReview.maxCommentLength} characters.'
                            : null,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: 'Google Maps link (optional)',
                      hintText: 'https://maps.app.goo.gl/…',
                      controller: _maps,
                      keyboardType: TextInputType.url,
                      validator: validateMapsUrl,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: _saving
                          ? 'Saving…'
                          : _editing
                          ? 'Save changes'
                          : 'Save place',
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
