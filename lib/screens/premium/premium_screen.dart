import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/premium_access_service.dart';
import '../courses/test_premium_offer_dialog.dart';

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  DateTime? _expiresAt;
  bool _checkingStatus = true;
  bool _startingTrial = false;
  bool _statusUnavailable = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    try {
      final expiry = await PremiumAccessService.activeTrialExpiry();
      if (!mounted) return;
      setState(() {
        _expiresAt = expiry;
        _statusUnavailable = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _statusUnavailable = true);
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  Future<void> _startTestTrial() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => const TestPremiumOfferDialog(),
    );
    if (accepted != true || !mounted) return;

    setState(() => _startingTrial = true);
    try {
      final expiry = await PremiumAccessService.startTestTrial();
      if (!mounted) return;
      setState(() {
        _expiresAt = expiry;
        _statusUnavailable = false;
      });
      _showMessage(
        'Premium test access is active until ${_formatDate(expiry)}. No payment was made.',
      );
    } catch (_) {
      _showMessage(
        'The test trial could not be started right now. Please try again later.',
      );
    } finally {
      if (mounted) setState(() => _startingTrial = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(message)));
  }

  String _formatDate(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const AppText('Nexora Premium')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          _hero(colors),
          const SizedBox(height: 18),
          _statusCard(colors),
          const SizedBox(height: 28),
          AppText(
            'More room to plan and study',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          _benefit(
            colors,
            Icons.calendar_view_month_rounded,
            'Extra semester',
            'Add courses from an additional academic phase to your plan.',
          ),
          const SizedBox(height: 10),
          _benefit(
            colors,
            Icons.menu_book_rounded,
            'Teacher PDF library',
            'Access published teacher PDFs while your membership is active.',
          ),
          const SizedBox(height: 10),
          _benefit(
            colors,
            Icons.bookmark_added_rounded,
            'Your purchases stay yours',
            'PDFs purchased individually remain available after Premium ends.',
          ),
          const SizedBox(height: 28),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppText(
                'Choose a plan',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              AppText(
                'Prices are estimates',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _PlanCard(
            name: 'Monthly',
            price: 'EGP 99',
            period: 'per month',
            detail: 'Flexible access, billed monthly when payments launch.',
          ),
          const SizedBox(height: 12),
          const _PlanCard(
            name: '3 months',
            price: 'EGP 249',
            period: 'every 3 months',
            detail: 'A lower monthly estimate for a full study term.',
          ),
          const SizedBox(height: 12),
          const _PlanCard(
            name: 'Yearly',
            price: 'EGP 799',
            period: 'per year',
            detail: 'Best value · about 33% less than paying monthly.',
            featured: true,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: kDebugMode && !_startingTrial ? _startTestTrial : null,
            icon: _startingTrial
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.workspace_premium_rounded),
            label: AppText(
              _startingTrial
                  ? 'Starting trial…'
                  : kDebugMode
                      ? 'Start 7-day test trial'
                      : 'Memberships coming soon',
            ),
          ),
          const SizedBox(height: 10),
          AppText(
            kDebugMode
                ? 'Preview only: the test trial does not charge money. Online payments are not available yet.'
                : 'Online payments are not available yet. These prices are estimates and may change.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  Widget _hero(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            Color.lerp(colors.primary, colors.tertiary, .5)!
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.onPrimary.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(16),
            ),
            child:
                Icon(Icons.workspace_premium_rounded, color: colors.onPrimary),
          ),
          const SizedBox(height: 18),
          AppText(
            'Your semester, with more possibilities.',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: colors.onPrimary,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
          ),
          const SizedBox(height: 8),
          AppText(
            'One membership for your extra semester and study resources.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: colors.onPrimary.withValues(alpha: .88),
                ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(ColorScheme colors) {
    final active = _expiresAt != null && _expiresAt!.isAfter(DateTime.now());
    final title = _checkingStatus
        ? 'Checking membership…'
        : active
            ? 'Premium is active'
            : _statusUnavailable
                ? 'Could not verify membership'
                : 'No active membership';
    final subtitle = _checkingStatus
        ? 'Please wait while we check your account.'
        : active
            ? 'Your access is active until ${_formatDate(_expiresAt!)}.'
            : _statusUnavailable
                ? 'We could not check your plan right now. Check your connection and try again.'
                : 'Compare the estimated plans below or try the test trial in debug mode.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              active ? Icons.verified_rounded : Icons.info_outline_rounded,
              color: active ? colors.primary : colors.onSurfaceVariant,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(title,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  AppText(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            if (_statusUnavailable)
              IconButton(
                tooltip: localizeUiText('Try again'),
                onPressed: () {
                  setState(() => _checkingStatus = true);
                  _refreshStatus();
                },
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
      ),
    );
  }

  Widget _benefit(
    ColorScheme colors,
    IconData icon,
    String title,
    String description,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  AppText(
                    description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.name,
    required this.price,
    required this.period,
    required this.detail,
    this.featured = false,
  });

  final String name;
  final String price;
  final String period;
  final String detail;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: featured ? colors.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 260;
            final planHeading = Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppText(name,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                if (featured) const _PlanBadge(label: 'BEST VALUE'),
              ],
            );
            final planDetail = AppText(
              detail,
              style: Theme.of(context).textTheme.bodySmall,
            );
            final priceDetails = Column(
              crossAxisAlignment:
                  compact ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                AppText(
                  price,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                AppText(period, style: Theme.of(context).textTheme.labelSmall),
              ],
            );

            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  planHeading,
                  const SizedBox(height: 5),
                  planDetail,
                  const SizedBox(height: 10),
                  priceDetails,
                ],
              );
            }

            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      planHeading,
                      const SizedBox(height: 5),
                      planDetail,
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                priceDetails,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PlanBadge extends StatelessWidget {
  const _PlanBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: AppText(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.onPrimary,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}
