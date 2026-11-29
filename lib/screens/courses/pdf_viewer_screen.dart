import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

class PdfViewerScreen extends StatefulWidget {
  final String filePath;
  final String fileName;

  const PdfViewerScreen({
    super.key,
    required this.filePath,
    required this.fileName,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late final PdfControllerPinch _controller;

  int _currentPage = 1;
  int? _totalPages;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _controller = PdfControllerPinch(
      document: PdfDocument.openFile(widget.filePath),
    );
  }

  Future<void> _previousPage() async {
    if (_currentPage <= 1) return;

    try {
      await _controller.previousPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    } catch (e) {
      debugPrint('Previous page error: $e');
    }
  }

  Future<void> _nextPage() async {
    final total = _totalPages;

    if (total == null || _currentPage >= total) {
      return;
    }

    try {
      await _controller.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    } catch (e) {
      debugPrint('Next page error: $e');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: AppText(
          widget.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: localizeUiText('Previous page'),
            onPressed: _currentPage > 1 ? _previousPage : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 4,
              ),
              child: AppText(
                '$_currentPage/${_totalPages ?? '...'}',
                style: theme.textTheme.labelLarge,
              ),
            ),
          ),
          IconButton(
            tooltip: localizeUiText('Next page'),
            onPressed: _totalPages != null && _currentPage < _totalPages!
                ? _nextPage
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 56,
                          color: colors.error,
                        ),
                        const SizedBox(height: 16),
                        AppText(
                          'Unable to open PDF',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        AppText(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const AppText('Go Back'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : PdfViewPinch(
              controller: _controller,
              minScale: 1.0,
              maxScale: 5.0,
              onPageChanged: (page) {
                if (!mounted) return;

                setState(() {
                  _currentPage = page;
                });
              },
              onDocumentLoaded: (document) {
                if (!mounted) return;

                setState(() {
                  _totalPages = document.pagesCount;
                });
              },
              onDocumentError: (error) {
                if (!mounted) return;

                debugPrint('[PDF VIEWER] Could not open PDF: $error');
                setState(() {
                  _errorMessage =
                      'This PDF could not be opened. Check the file and try again.';
                });
              },
            ),
    );
  }
}
