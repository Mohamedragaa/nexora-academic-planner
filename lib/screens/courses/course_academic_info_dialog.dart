import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../services/premium_access_service.dart';
import 'test_premium_offer_dialog.dart';

class CourseAcademicInfo {
  const CourseAcademicInfo({
    required this.name,
    required this.major,
    required this.phase,
    this.priceMinorUnits,
  });

  final String name;
  final String major;
  final String phase;
  final int? priceMinorUnits;
}

/// Captures course identity and academic placement without owning persistence.
class CourseAcademicInfoDialog extends StatefulWidget {
  const CourseAcademicInfoDialog({
    super.key,
    this.initialName = '',
    this.initialMajor = '',
    this.initialPhase = '',
    this.showPrice = false,
    this.initialPriceMinorUnits,
  });

  final String initialName;
  final String initialMajor;
  final String initialPhase;
  final bool showPrice;
  final int? initialPriceMinorUnits;

  @override
  State<CourseAcademicInfoDialog> createState() =>
      _CourseAcademicInfoDialogState();
}

class _CourseAcademicInfoDialogState extends State<CourseAcademicInfoDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _majorController;
  late final TextEditingController _priceController;
  late String _phase;
  bool _checkingPremium = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _majorController = TextEditingController(text: widget.initialMajor);
    _priceController = TextEditingController(
      text: widget.initialPriceMinorUnits == null
          ? ''
          : (widget.initialPriceMinorUnits! / 100).toStringAsFixed(2),
    );
    _phase =
        _validPhases.contains(widget.initialPhase) ? widget.initialPhase : '';
  }

  static const _validPhases = {'', 'first', 'second', 'extra'};

  @override
  void dispose() {
    _nameController.dispose();
    _majorController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final rawPrice = _priceController.text.trim().replaceAll(',', '.');
    final amount = rawPrice.isEmpty ? null : double.tryParse(rawPrice);
    if (widget.showPrice &&
        rawPrice.isNotEmpty &&
        (amount == null || amount <= 0 || amount > 1000000)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Enter a valid course price in EGP.')),
      );
      return;
    }

    if (_phase == 'extra') {
      setState(() => _checkingPremium = true);
      DateTime? expiry;
      try {
        expiry = await PremiumAccessService.activeTrialExpiry();
      } catch (_) {
        if (!mounted) return;
        setState(() => _checkingPremium = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText(
                'Could not verify Premium. Check your connection and try again.'),
          ),
        );
        return;
      }
      if (!mounted) return;
      setState(() => _checkingPremium = false);
      if (expiry == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText(
              'Premium is required for the extra semester. Choose another phase or activate Premium.',
            ),
          ),
        );
        return;
      }
    }

    Navigator.of(context).pop(
      CourseAcademicInfo(
        name: name,
        major: _majorController.text.trim(),
        phase: _phase,
        priceMinorUnits:
            widget.showPrice && amount != null ? (amount * 100).round() : null,
      ),
    );
  }

  Future<void> _selectPhase(String? value) async {
    if (value == null) return;
    if (value != 'extra') {
      setState(() => _phase = value);
      return;
    }

    var expiry = await PremiumAccessService.activeTrialExpiry();
    if (expiry == null) {
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (_) => const TestPremiumOfferDialog(),
      );
      if (accepted != true || !mounted) return;

      try {
        expiry = await PremiumAccessService.startTestTrial();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: AppText('Could not start test trial: $error')),
        );
        return;
      }
    }

    if (!mounted) return;
    setState(() => _phase = 'extra');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText(
          'Test Premium is active through '
          '${MaterialLocalizations.of(context).formatMediumDate(expiry)}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialName.isNotEmpty;

    return AlertDialog(
      title: AppText(isEditing ? 'Edit Course' : 'Add New Course'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: localizeUiText('Course Name'),
                hintText: localizeUiText('Enter course name'),
                prefixIcon: Icon(Icons.menu_book_rounded),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => FocusScope.of(context).nextFocus(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _majorController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: localizeUiText('Major (optional)'),
                hintText: localizeUiText('e.g. Computer Science'),
                prefixIcon: Icon(Icons.account_tree_outlined),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 14),
            if (widget.showPrice) ...[
              TextField(
                controller: _priceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: localizeUiText('Course price (EGP, optional)'),
                  hintText: localizeUiText('Leave empty if not set'),
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
              ),
              const SizedBox(height: 6),
              const AppText(
                'Saved for later. Payments are not enabled yet.',
                textAlign: TextAlign.start,
              ),
              const SizedBox(height: 12),
            ],
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _phase,
              decoration: InputDecoration(
                labelText: localizeUiText('Academic phase'),
                prefixIcon: Icon(Icons.calendar_month_outlined),
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: '', child: AppText('Not set')),
                DropdownMenuItem(value: 'first', child: AppText('Semester 1')),
                DropdownMenuItem(value: 'second', child: AppText('Semester 2')),
                DropdownMenuItem(
                  value: 'extra',
                  child: Row(
                    children: [
                      Icon(Icons.workspace_premium_rounded, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: AppText(
                          'Extra semester · Premium',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: _selectPhase,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const AppText('Cancel'),
        ),
        FilledButton(
          onPressed: _checkingPremium ? null : _save,
          child: _checkingPremium
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : AppText(isEditing ? 'Save Changes' : 'Add Course'),
        ),
      ],
    );
  }
}
