import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../services/paid_course_service.dart';
import 'pdf_viewer_screen.dart';
import '../premium/premium_screen.dart';

class PaidCourseLibraryScreen extends StatefulWidget {
  const PaidCourseLibraryScreen({
    super.key,
    required this.userType,
  });

  final String userType;

  @override
  State<PaidCourseLibraryScreen> createState() =>
      _PaidCourseLibraryScreenState();
}

class _PaidCourseLibraryScreenState extends State<PaidCourseLibraryScreen> {
  final PaidCourseService _service = PaidCourseService();
  final Set<String> _workingIds = {};
  bool _isPublishing = false;

  bool get _isTeacher => widget.userType.trim().toLowerCase() == 'teacher';

  Stream<List<PaidCoursePdf>> get _courses =>
      _isTeacher ? _service.watchTeacherUploads() : _service.watchMarketplace();

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(message)));
  }

  Future<void> _publishPdf() async {
    final details = await showDialog<_PaidPdfDraft>(
      context: context,
      builder: (_) => const _PaidPdfDraftDialog(),
    );
    if (details == null || !mounted) return;

    setState(() => _isPublishing = true);
    try {
      await _service.publishPdf(
        title: details.title,
        major: details.major,
        priceMinorUnits: details.priceMinorUnits,
      );
      _showMessage('Paid PDF published. Test mode: no payment is collected.');
    } catch (error) {
      _showMessage('Could not publish PDF: $error');
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  Future<void> _buy(PaidCoursePdf pdf) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Test purchase'),
        content: AppText(
          'Unlock "${pdf.title}" for ${pdf.displayPrice}? '
          'This is a test purchase. No money will be charged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const AppText('Unlock PDF'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() => _workingIds.add(pdf.id));
    try {
      await _service.simulatePurchase(pdf.id);
      _showMessage('PDF unlocked in test mode. No payment was made.');
    } catch (error) {
      _showMessage('Could not unlock PDF: $error');
    } finally {
      if (mounted) setState(() => _workingIds.remove(pdf.id));
    }
  }

  Future<void> _openPdf(PaidCoursePdf pdf) async {
    setState(() => _workingIds.add(pdf.id));
    try {
      if (!await _service.canAccess(pdf)) {
        _showMessage('Purchase this PDF or start Premium to download it.');
        return;
      }

      final file = await _service.download(pdf);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(
            filePath: file.path,
            fileName: '${pdf.title}.pdf',
          ),
        ),
      );
    } catch (error) {
      _showMessage('Could not open PDF: $error');
    } finally {
      if (mounted) setState(() => _workingIds.remove(pdf.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AppText(_isTeacher ? 'My paid PDFs' : 'Paid PDF courses'),
        actions: [
          IconButton(
            tooltip: localizeUiText('Premium plans and benefits'),
            onPressed: () {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const PremiumScreen(),
                ),
              );
            },
            icon: const Icon(Icons.workspace_premium_rounded),
          ),
        ],
      ),
      floatingActionButton: _isTeacher
          ? FloatingActionButton.extended(
              onPressed: _isPublishing ? null : _publishPdf,
              icon: _isPublishing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_rounded),
              label: AppText(_isPublishing ? 'Publishing...' : 'Publish PDF'),
            )
          : null,
      body: StreamBuilder<List<PaidCoursePdf>>(
        stream: _courses,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                _buildLibraryHero(),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 42,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(height: 12),
                        AppText(
                          'The PDF library could not load.',
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        const AppText(
                          'Check your connection and account access, then try again.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () => setState(() {}),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const AppText('Try again'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final pdfs = [...?snapshot.data]..sort((a, b) =>
              (b.createdAt ?? DateTime(0))
                  .compareTo(a.createdAt ?? DateTime(0)));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              _buildLibraryHero(),
              const SizedBox(height: 12),
              if (!_isTeacher)
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const message = AppText(
                          'Premium includes published teacher PDFs while '
                          'your membership is active. PDFs bought one by '
                          'one stay yours after it ends.',
                        );
                        final plansButton = TextButton(
                          onPressed: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => const PremiumScreen(),
                              ),
                            );
                          },
                          child: const AppText('View plans'),
                        );
                        final compact = constraints.maxWidth < 340;
                        const summary = Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.workspace_premium_rounded),
                            SizedBox(width: 10),
                            Expanded(child: message),
                          ],
                        );

                        if (compact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              summary,
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: plansButton,
                              ),
                            ],
                          );
                        }

                        return Row(
                          children: [
                            const Icon(Icons.workspace_premium_rounded),
                            const SizedBox(width: 10),
                            const Expanded(child: message),
                            plansButton,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              if (kDebugMode)
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: AppText(
                      'TEST MODE • purchases do not charge money',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              if (pdfs.isEmpty) _buildEmptyLibrary(),
              for (final pdf in pdfs) _buildPdfCard(pdf),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLibraryHero() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            Color.lerp(colors.primary, colors.tertiary, .5)!
          ],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.onPrimary.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              _isTeacher
                  ? Icons.upload_file_rounded
                  : Icons.picture_as_pdf_rounded,
              color: colors.onPrimary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  _isTeacher
                      ? 'Share your teaching materials'
                      : 'Study resources for your major',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 5),
                AppText(
                  _isTeacher
                      ? 'Upload a PDF, set its subject and price, and make it available to students.'
                      : 'Browse paid PDFs from teachers or unlock the full library with Premium.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onPrimary.withValues(alpha: .9),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyLibrary() {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      child: Column(
        children: [
          Icon(
            _isTeacher ? Icons.upload_file_rounded : Icons.menu_book_rounded,
            size: 42,
            color: colors.primary,
          ),
          const SizedBox(height: 10),
          AppText(
            _isTeacher ? 'Your paid library is ready' : 'No paid PDFs yet',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          AppText(
            _isTeacher
                ? 'Publish your first PDF and set an estimated price for students.'
                : 'Teacher resources will appear here when they are published.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPdfCard(PaidCoursePdf pdf) {
    final isWorking = _workingIds.contains(pdf.id);
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppText(
                    pdf.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoBadge(
                  icon: Icons.lock_rounded,
                  label: _isTeacher ? 'FOR SALE' : 'PAID PDF',
                ),
                _InfoBadge(
                  icon: Icons.account_tree_outlined,
                  label: pdf.major,
                ),
                _InfoBadge(
                  icon: Icons.payments_outlined,
                  label: pdf.displayPrice,
                  emphasized: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<bool>(
              future: _service.canAccess(pdf),
              builder: (context, snapshot) {
                final canAccess = snapshot.data == true;
                return SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: isWorking ||
                            snapshot.connectionState ==
                                ConnectionState.waiting ||
                            (!canAccess && !kDebugMode)
                        ? null
                        : canAccess
                            ? () => _openPdf(pdf)
                            : () => _buy(pdf),
                    icon: isWorking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(canAccess
                            ? Icons.download_rounded
                            : Icons.lock_open_rounded),
                    label: AppText(canAccess
                        ? 'Download PDF'
                        : _isTeacher
                            ? 'Your PDF'
                            : kDebugMode
                                ? 'Test purchase • ${pdf.displayPrice}'
                                : 'Purchases unavailable'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PaidPdfDraft {
  const _PaidPdfDraft({
    required this.title,
    required this.major,
    required this.priceMinorUnits,
  });

  final String title;
  final String major;
  final int priceMinorUnits;
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.icon,
    required this.label,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: emphasized
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: emphasized
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 5),
          AppText(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: emphasized
                      ? colors.onPrimaryContainer
                      : colors.onSurfaceVariant,
                  fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _PaidPdfDraftDialog extends StatefulWidget {
  const _PaidPdfDraftDialog();

  @override
  State<_PaidPdfDraftDialog> createState() => _PaidPdfDraftDialogState();
}

class _PaidPdfDraftDialogState extends State<_PaidPdfDraftDialog> {
  final _titleController = TextEditingController();
  final _majorController = TextEditingController();
  final _priceController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _majorController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _continue() {
    final title = _titleController.text.trim();
    final major = _majorController.text.trim();
    final amount =
        double.tryParse(_priceController.text.trim().replaceAll(',', '.'));
    if (title.isEmpty || major.isEmpty || amount == null || amount <= 0) {
      setState(() => _error = 'Enter a title, major, and positive EGP price.');
      return;
    }
    Navigator.of(context).pop(
      _PaidPdfDraft(
        title: title,
        major: major,
        priceMinorUnits: (amount * 100).round(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('Publish a paid PDF'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              textInputAction: TextInputAction.next,
              decoration:
                  InputDecoration(labelText: localizeUiText('PDF title')),
            ),
            TextField(
              controller: _majorController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: localizeUiText('Major')),
            ),
            TextField(
              controller: _priceController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              decoration:
                  InputDecoration(labelText: localizeUiText('Price (EGP)')),
              onSubmitted: (_) => _continue(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              AppText(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 10),
            const AppText(
              'PDF only • up to 50 MB • test mode does not collect payments',
              style: TextStyle(fontSize: 12),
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
          onPressed: _continue,
          child: const AppText('Choose PDF'),
        ),
      ],
    );
  }
}
