import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

class TestPremiumOfferDialog extends StatelessWidget {
  const TestPremiumOfferDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.workspace_premium_rounded),
      title: const AppText('Try Premium'),
      content: const AppText(
        'Premium includes the extra semester and access to all published '
        'teacher PDFs while your subscription is active. PDFs you buy '
        'individually stay yours after Premium ends. More benefits, such as '
        'advanced AI tools, may be added in the future. '
        'This one-time 7-day test trial does not charge money.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const AppText('Not now'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const AppText('Start test trial'),
        ),
      ],
    );
  }
}
