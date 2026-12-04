import 'package:flutter/material.dart';

Future<num?> showDiaryAmountDialog({
  required BuildContext context,
  required String title,
  required String label,
  required String unit,
  num? currentValue,
  bool wholeNumber = false,
}) {
  final form = GlobalKey<FormState>();
  num? submitted;

  return showDialog<num>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text(title),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: currentValue?.toString(),
              keyboardType: TextInputType.numberWithOptions(
                decimal: !wholeNumber,
              ),
              decoration: InputDecoration(labelText: label, suffixText: unit),
              autofocus: true,
              validator: (text) {
                final input = text?.trim() ?? '';
                submitted =
                    wholeNumber ? int.tryParse(input) : double.tryParse(input);
                final amount = submitted;
                if (amount == null || !amount.isFinite || amount <= 0) {
                  return wholeNumber
                      ? 'Enter a positive whole number.'
                      : 'Enter a positive amount.';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(dialogContext, submitted);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
  );
}
