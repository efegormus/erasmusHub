import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/terms.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/post_permissions.dart';
import '../../models/exchange_experience.dart';
import '../../models/post.dart';
import '../../models/university.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/university_provider.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/empty_view.dart';
import '../../providers/post_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/session_provider.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/app_text_field.dart';
import 'post_error_message.dart';
import 'widgets/confirmation_dialog.dart';
import 'widgets/form_widgets.dart';
import 'widgets/rating_row.dart';

/// New post form (screen 09). A valid post is saved to Firestore through
/// PostProvider with the signed-in user as its author. Users can only write
/// about their home university and the host universities of their going or
/// returned exchanges; the other universities are not offered.
///
/// With [editPostId] the same form edits an existing post: the fields start
/// with the post's values, the title is "Edit post" and the button "Save".
/// Only the author of the post gets the form.
class NewPostScreen extends StatefulWidget {
  const NewPostScreen({super.key, this.universityId, this.editPostId});

  /// Preselects the host university when opened from a University page.
  final String? universityId;

  /// The post to edit. Null opens the form for a new post.
  final String? editPostId;

  @override
  State<NewPostScreen> createState() => _NewPostScreenState();
}

class _NewPostScreenState extends State<NewPostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _courses = TextEditingController();
  final _tips = TextEditingController();
  String? _universityId;
  List<University>? _universities;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
    _initializing = false;
  }

  bool get _isEditing => widget.editPostId != null;

  /// The post being edited, once it has loaded.
  Post? _editing;

  /// The post to edit was not found.
  bool _editMissing = false;

  StreamSubscription<Post?>? _editSubscription;

  /// True while initState runs, where setState is not allowed yet.
  bool _initializing = true;

  void _update(VoidCallback change) =>
      _initializing ? change() : setState(change);

  /// Fills the form once with the post to edit. Later changes to the post
  /// do not overwrite what the user is typing.
  void _watchEditedPost() {
    unawaited(_editSubscription?.cancel());
    _editSubscription = context
        .read<PostProvider>()
        .watchPost(widget.editPostId!)
        .listen(
          (post) {
            if (!mounted || _editing != null) return;
            _update(() {
              if (post == null) {
                _editMissing = true;
              } else {
                _editMissing = false;
                _fill(post);
              }
            });
          },
          onError: (Object _) {
            if (mounted && _editing == null) _update(() => _failed = true);
          },
        );
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      if (_isEditing) {
        _watchEditedPost();
        return;
      }
      final universities = await context.read<UniversityProvider>().loadAll();
      if (!mounted) return;
      setState(() {
        _universities = universities;
        if (universities.any((u) => u.id == widget.universityId)) {
          _universityId = widget.universityId;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String? _term;
  ExchangeProgram _program = ExchangeProgram.erasmus;
  final Map<RatingCategory, int> _ratings = {};
  bool _isPublishing = false;

  /// Starts the form with the values of [post] for editing.
  void _fill(Post post) {
    _editing = post;
    _universityId = post.universityId;
    _term = post.term;
    _program = post.program;
    _ratings
      ..clear()
      ..addAll(post.ratings);
    _courses.text = post.courses.join(', ');
    _tips.text = post.tip;
  }

  @override
  void dispose() {
    unawaited(_editSubscription?.cancel());
    _courses.dispose();
    _tips.dispose();
    super.dispose();
  }

  List<String> _parseCourses() => _courses.text
      .split(',')
      .map((course) => course.trim())
      .where((course) => course.isNotEmpty)
      .toList();

  static const _coursesMaxLength = 300;
  static const _tipsMaxLength = 1000;

  static String? _tooLong(String? value, int max) =>
      (value ?? '').trim().length > max ? 'Use at most $max characters.' : null;

  String? _validateCourses(String? value) => _parseCourses().isEmpty
      ? 'Add at least one course.'
      : _tooLong(value, _coursesMaxLength);

  /// The form has no title field, so the title comes from the tip.
  String _titleFor(String universityName, String tip) {
    if (tip.isEmpty) return 'My experience at $universityName';
    final firstSentence = tip.split(RegExp(r'[.!?\n]')).first.trim();
    final title = firstSentence.isEmpty ? tip : firstSentence;
    // Cut by whole characters: half an emoji is not valid text.
    final characters = title.characters;
    return characters.length > 60 ? '${characters.take(57)}...' : title;
  }

  /// Checks the form and scrolls to the first field with an error, because
  /// the button is at the bottom and the error can be off the screen.
  bool _validateForm() {
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isEmpty) return true;
    Scrollable.ensureVisible(
      invalid.first.context,
      alignment: 0.1,
      duration: const Duration(milliseconds: 300),
    );
    return false;
  }

  Future<void> _publish() async {
    if (_isPublishing || !_validateForm()) return;
    final uid = context.read<SessionProvider>().session?.uid;
    if (uid == null) {
      showAppSnackBar(
        context,
        message: 'Please sign in again to publish.',
        isError: true,
      );
      return;
    }
    final profile = context.read<ProfileProvider>().profile;
    final posts = context.read<PostProvider>();
    final connectivity = context.read<ConnectivityProvider>();
    final university = _universities!.firstWhere((u) => u.id == _universityId);
    if (!canPostAbout(profile, university.name)) {
      showAppSnackBar(context, message: kPostNotAllowedMessage, isError: true);
      return;
    }
    final tip = _tips.text.trim();
    final post = Post(
      // Firestore picks the real id when the post is saved.
      id: '',
      universityId: university.id,
      universityName: university.name,
      title: _titleFor(university.name, tip),
      author: profile?.name ?? '',
      authorId: uid,
      term: _term!,
      major: profile?.major ?? '',
      program: _program,
      courses: _parseCourses(),
      ratings: Map.of(_ratings),
      tip: tip,
    );
    setState(() => _isPublishing = true);
    try {
      await posts.createPost(post);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      showAppSnackBar(
        context,
        message: postErrorMessage(
          error,
          'Could not publish your post. Please try again.',
        ),
        isError: true,
      );
      return;
    }
    if (!mounted) return;
    // Stop the spinner so it does not keep running behind the dialog.
    setState(() => _isPublishing = false);
    // Offline the post is only saved on the device and sent later.
    final online = connectivity.isOnline;
    showAppSnackBar(
      context,
      message: online
          ? 'Post published on the ${university.name} page.'
          : 'Post saved on this device.',
    );
    await showConfirmationDialog(
      context,
      title: online ? 'Post published' : 'Post saved',
      message: online
          ? 'Your experience is now visible on the ${university.name} page.'
          : 'Others can see it on the ${university.name} page after you are '
                'back online.',
    );
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.university(university.id));
    }
  }

  /// Saves the edited fields. The author, university and date stay as they
  /// were; the title only changes when the tip it comes from changes.
  Future<void> _save() async {
    final old = _editing;
    if (old == null || _isPublishing || !_validateForm()) return;
    final posts = context.read<PostProvider>();
    final tip = _tips.text.trim();
    final updated = Post(
      id: old.id,
      universityId: old.universityId,
      universityName: old.universityName,
      title: tip == old.tip ? old.title : _titleFor(old.universityName, tip),
      author: old.author,
      authorId: old.authorId,
      showInMatches: old.showInMatches,
      term: _term!,
      major: old.major,
      program: _program,
      courses: _parseCourses(),
      ratings: Map.of(_ratings),
      tip: tip,
      createdAt: old.createdAt,
    );
    setState(() => _isPublishing = true);
    try {
      await posts.updatePost(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      showAppSnackBar(
        context,
        message: postErrorMessage(
          error,
          'Could not save your changes. Please try again.',
        ),
        isError: true,
      );
      return;
    }
    if (!mounted) return;
    setState(() => _isPublishing = false);
    showAppSnackBar(context, message: 'Post updated.');
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.post(old.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isEditing) return _buildEdit(context);
    final profiles = context.watch<ProfileProvider>();
    final universities = _universities;
    final allowed = universities == null
        ? const <University>[]
        : postableUniversities(profiles.profile, universities);
    // Opened for one university that exists but is not allowed.
    final openedForBlocked =
        universities != null &&
        universities.any((u) => u.id == widget.universityId) &&
        !allowed.any((u) => u.id == widget.universityId);
    final selectedId = allowed.any((u) => u.id == _universityId)
        ? _universityId
        : null;
    return Scaffold(
      appBar: AppBar(title: const Text('New post')),
      body: _failed
          ? ErrorView(title: 'Could not load universities', onRetry: _load)
          : universities == null || profiles.isLoading
          ? const LoadingView()
          : universities.isEmpty
          ? EmptyView(
              title: 'No universities found',
              message: 'Add a university before publishing.',
              actionLabel: 'Add university',
              onAction: () async {
                await context.push(AppRoutes.addUniversity);
                if (mounted) await _load();
              },
            )
          : openedForBlocked || allowed.isEmpty
          ? const EmptyView(
              icon: Icons.lock_outline,
              message: kPostNotAllowedMessage,
            )
          : _buildForm(
              context,
              universityItems: [
                for (final university in allowed)
                  DropdownMenuItem(
                    value: university.id,
                    child: Text(
                      university.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              selectedId: selectedId,
            ),
    );
  }

  /// Edit mode: waits for the post, then gives the form only to its author.
  Widget _buildEdit(BuildContext context) {
    final uid = context.watch<SessionProvider>().session?.uid;
    final post = _editing;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit post')),
      body: _failed
          ? ErrorView(title: 'Could not load this post', onRetry: _load)
          : _editMissing
          ? const Center(child: Text('This post is not available.'))
          : post == null
          ? const LoadingView()
          : post.authorId == null || post.authorId != uid
          ? const EmptyView(
              icon: Icons.lock_outline,
              message: 'You can only edit your own posts.',
            )
          : _buildForm(
              context,
              universityItems: [
                DropdownMenuItem(
                  value: post.universityId,
                  child: Text(
                    post.universityName,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selectedId: post.universityId,
            ),
    );
  }

  Widget _buildForm(
    BuildContext context, {
    required List<DropdownMenuItem<String>> universityItems,
    required String? selectedId,
  }) => SafeArea(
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
                LabeledField(
                  label: 'Host university',
                  child: DropdownButtonFormField<String>(
                    initialValue: selectedId,
                    isExpanded: true,
                    decoration: dropdownDecoration(
                      context,
                      'Select university',
                    ),
                    items: universityItems,
                    // The university of a post cannot be changed.
                    onChanged: _isEditing
                        ? null
                        : (value) => _universityId = value,
                    validator: (value) =>
                        value == null ? 'Please select a university.' : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                LabeledField(
                  label: 'Term',
                  child: DropdownButtonFormField<String>(
                    initialValue: _term,
                    isExpanded: true,
                    decoration: dropdownDecoration(context, 'e.g. Fall 2025'),
                    items: [
                      for (final term in kTerms)
                        DropdownMenuItem(value: term, child: Text(term)),
                      // An older post can have a term that is no
                      // longer offered; keep it selectable.
                      if (_term != null && !kTerms.contains(_term))
                        DropdownMenuItem(value: _term, child: Text(_term!)),
                    ],
                    onChanged: (value) => _term = value,
                    validator: (value) =>
                        value == null ? 'Please select a term.' : null,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Courses taken',
                  controller: _courses,
                  hintText: 'Add courses',
                  textInputAction: TextInputAction.next,
                  validator: _validateCourses,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Separate courses with commas.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                LabeledField(
                  label: 'Program',
                  child: SegmentedButton<ExchangeProgram>(
                    segments: [
                      for (final program in ExchangeProgram.values)
                        ButtonSegment(
                          value: program,
                          label: Text(program.label),
                        ),
                    ],
                    selected: {_program},
                    onSelectionChanged: (selection) =>
                        setState(() => _program = selection.first),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Ratings', style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.xs),
                for (final category in RatingCategory.values)
                  FormField<int>(
                    initialValue: _ratings[category] ?? 0,
                    validator: (value) =>
                        value == null || value < 1 || value > 5
                        ? 'Give 1 to 5 stars.'
                        : null,
                    builder: (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RatingRow(
                          label: category.label,
                          value: field.value ?? 0,
                          onChanged: (value) {
                            _ratings[category] = value;
                            field.didChange(value);
                          },
                        ),
                        if (field.hasError) FieldError(field.errorText!),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Tips',
                  controller: _tips,
                  hintText: 'Share advice for future students…',
                  maxLines: 4,
                  validator: (value) => _tooLong(value, _tipsMaxLength),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _isPublishing
                      ? null
                      : _isEditing
                      ? _save
                      : _publish,
                  child: _isPublishing
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isEditing ? 'Save' : 'Publish'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
