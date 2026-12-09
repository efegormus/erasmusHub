import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// Country field that opens a sheet with a search box. Typing narrows the
/// list, so students never scroll through every country.
class CountryPickerField extends FormField<String> {
  CountryPickerField({
    super.key,
    required List<String> countries,
    required ValueChanged<String?> onChanged,
    super.initialValue,
    super.validator,
    String hint = 'Select country',
  }) : super(
         builder: (field) {
           final context = field.context;
           return InkWell(
             borderRadius: BorderRadius.circular(12),
             onTap: () async {
               final picked = await showModalBottomSheet<String>(
                 context: context,
                 isScrollControlled: true,
                 showDragHandle: true,
                 builder: (_) =>
                     _CountrySheet(countries: countries, selected: field.value),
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
                 field.value ?? hint,
                 overflow: TextOverflow.ellipsis,
                 style: field.value == null
                     ? TextStyle(color: Theme.of(context).hintColor)
                     : null,
               ),
             ),
           );
         },
       );
}

class _CountrySheet extends StatefulWidget {
  const _CountrySheet({required this.countries, required this.selected});

  final List<String> countries;
  final String? selected;

  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final country in widget.countries)
        if (country.toLowerCase().contains(query)) country,
    ];
    final height = MediaQuery.sizeOf(context).height * 0.7;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: height,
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
                decoration: const InputDecoration(
                  hintText: 'Search country',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const Center(child: Text('No country found.'))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final country = shown[index];
                        return ListTile(
                          title: Text(country),
                          trailing: country == widget.selected
                              ? const Icon(Icons.check)
                              : null,
                          onTap: () => Navigator.of(context).pop(country),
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
