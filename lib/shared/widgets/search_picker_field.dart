import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// One choice in a [SearchPickerField]. [value] is what the form keeps,
/// [label] is what the student sees and searches, [subtitle] is optional
/// extra text that is searched too (for example a university's city).
class PickerOption {
  const PickerOption({required this.value, required this.label, this.subtitle});

  final String value;
  final String label;
  final String? subtitle;
}

/// Form field that opens a sheet with a search box. Typing narrows the list,
/// so a long list (every country, every university) never needs scrolling.
class SearchPickerField extends FormField<String> {
  SearchPickerField({
    super.key,
    required List<PickerOption> options,
    required ValueChanged<String?> onChanged,
    required String hint,
    required String searchHint,
    required String emptyText,
    super.initialValue,
    super.validator,
  }) : super(
         builder: (field) {
           final context = field.context;
           String? selectedLabel;
           for (final option in options) {
             if (option.value == field.value) selectedLabel = option.label;
           }
           return InkWell(
             borderRadius: BorderRadius.circular(12),
             onTap: () async {
               final picked = await showModalBottomSheet<String>(
                 context: context,
                 isScrollControlled: true,
                 showDragHandle: true,
                 builder: (_) => _PickerSheet(
                   options: options,
                   selected: field.value,
                   searchHint: searchHint,
                   emptyText: emptyText,
                 ),
               );
               if (picked == null) return;
               field.didChange(picked);
               onChanged(picked);
             },
             child: InputDecorator(
               decoration: InputDecoration(
                 errorText: field.errorText,
                 errorMaxLines: 3,
                 filled: true,
                 fillColor: Theme.of(context).scaffoldBackgroundColor,
                 border: OutlineInputBorder(
                   borderRadius: BorderRadius.circular(12),
                 ),
                 enabledBorder: OutlineInputBorder(
                   borderRadius: BorderRadius.circular(12),
                   borderSide: BorderSide(
                     color: Theme.of(context).colorScheme.outline,
                   ),
                 ),
                 suffixIcon: const Icon(Icons.arrow_drop_down),
               ),
               child: Text(
                 selectedLabel ?? hint,
                 overflow: TextOverflow.ellipsis,
                 style: selectedLabel == null
                     ? TextStyle(color: Theme.of(context).hintColor)
                     : null,
               ),
             ),
           );
         },
       );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({
    required this.options,
    required this.selected,
    required this.searchHint,
    required this.emptyText,
  });

  final List<PickerOption> options;
  final String? selected;
  final String searchHint;
  final String emptyText;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final option in widget.options)
        if (option.label.toLowerCase().contains(query) ||
            (option.subtitle?.toLowerCase().contains(query) ?? false))
          option,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text(widget.emptyText))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final option = shown[index];
                        return ListTile(
                          title: Text(option.label),
                          subtitle: option.subtitle == null
                              ? null
                              : Text(option.subtitle!),
                          trailing: option.value == widget.selected
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () => Navigator.of(context).pop(option.value),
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
