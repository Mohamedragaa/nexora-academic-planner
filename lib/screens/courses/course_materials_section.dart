import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../services/course_material_service.dart';
import 'pdf_viewer_screen.dart';

class CourseMaterialsSection extends StatefulWidget {
  final String courseId;
  final String userType;

  const CourseMaterialsSection({
    super.key,
    required this.courseId,
    required this.userType,
  });

  @override
  State<CourseMaterialsSection> createState() => _CourseMaterialsSectionState();
}

class _CourseMaterialsSectionState extends State<CourseMaterialsSection> {
  List<CourseMaterial> _materials = [];

  bool _isLoading = true;
  bool _isUploading = false;

  String? _error;

  final Set<String> _deletingIds = {};
  final Set<String> _openingIds = {};

  @override
  void initState() {
    super.initState();
    _loadMaterials();
  }

  @override
  void didUpdateWidget(covariant CourseMaterialsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseId != widget.courseId ||
        oldWidget.userType != widget.userType) {
      _materials = [];
      _loadMaterials();
    }
  }

  // --------------------------------------------------
  // LOAD COURSE MATERIALS
  // --------------------------------------------------

  Future<void> _loadMaterials({bool showLoader = true}) async {
    if (showLoader && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final materials = await CourseMaterialService.instance.getCourseMaterials(
        courseId: widget.courseId,
        userType: widget.userType,
      );

      if (!mounted) return;

      setState(() {
        _materials = materials;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = _cleanError(e);
      });
    } finally {
      if (mounted && showLoader) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // UPLOAD PDF
  // --------------------------------------------------

  Future<void> _uploadPdf() async {
    if (_isUploading) return;

    setState(() {
      _isUploading = true;
    });

    try {
      final uploaded = await CourseMaterialService.instance.pickAndUploadPdf(
        courseId: widget.courseId,
        userType: widget.userType,
      );

      if (!mounted || uploaded == null) return;

      await _loadMaterials(showLoader: false);
      if (!mounted) return;

      if (_error == null) {
        _showMessage('تم رفع الملف بنجاح: ${uploaded.name}');
      } else {
        _showMessage('تم رفع الملف، لكن تعذّر تحديث قائمة الملفات.');
      }
    } catch (e) {
      if (!mounted) return;
      _showMessage('تعذّر رفع الملف: ${_cleanError(e)}');
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // OPEN PDF INSIDE THE APP
  // --------------------------------------------------

  Future<void> _openMaterial(CourseMaterial material) async {
    if (_openingIds.contains(material.fileId) ||
        _deletingIds.contains(material.fileId)) {
      return;
    }

    setState(() {
      _openingIds.add(material.fileId);
    });

    try {
      final String filePath =
          await CourseMaterialService.instance.downloadPdfToTemporaryFile(
        courseId: widget.courseId,
        fileId: material.fileId,
        fileName: material.name,
        userType: widget.userType,
      );

      if (!mounted) return;

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) => PdfViewerScreen(
            filePath: filePath,
            fileName: material.name,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage('تعذّر فتح الملف: ${_cleanError(e)}');
    } finally {
      if (mounted) {
        setState(() {
          _openingIds.remove(material.fileId);
        });
      }
    }
  }

  // --------------------------------------------------
  // DELETE PDF
  // --------------------------------------------------

  Future<void> _deleteMaterial(CourseMaterial material) async {
    if (_deletingIds.contains(material.fileId) ||
        _openingIds.contains(material.fileId)) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Delete PDF?'),
        content: AppText('Are you sure you want to delete "${material.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const AppText('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingIds.add(material.fileId);
    });

    try {
      await CourseMaterialService.instance.deleteMaterial(
        courseId: widget.courseId,
        fileId: material.fileId,
        userType: widget.userType,
      );

      if (!mounted) return;

      setState(() {
        _materials.removeWhere((item) => item.fileId == material.fileId);
        _error = null;
      });
      _showMessage('تم حذف الملف بنجاح.');
    } catch (e) {
      if (!mounted) return;
      _showMessage('تعذّر حذف الملف: ${_cleanError(e)}');
    } finally {
      if (mounted) {
        setState(() {
          _deletingIds.remove(material.fileId);
        });
      }
    }
  }

  // --------------------------------------------------
  // FILE SIZE
  // --------------------------------------------------

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  // --------------------------------------------------
  // ERROR AND MESSAGE HELPERS
  // --------------------------------------------------

  String _cleanError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // --------------------------------------------------
  // BUILD UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.folder_open_rounded,
                    color: colors.onPrimaryContainer,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        'Study Materials',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AppText(
                        'PDF lectures and course files',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: localizeUiText('Refresh files'),
                  onPressed: _isLoading ? null : () => _loadMaterials(),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: _isUploading ? null : _uploadPdf,
                icon: _isUploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file_rounded),
                label: AppText(_isUploading ? 'Uploading...' : 'Upload PDF'),
              ),
            ),
            if (_isUploading) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 16),
            if (_isLoading && _materials.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _buildErrorState(context)
            else if (_materials.isEmpty)
              _buildEmptyState(context)
            else
              _buildMaterialsList(context),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ERROR STATE
  // --------------------------------------------------

  Widget _buildErrorState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(Icons.error_outline_rounded, size: 36, color: colors.error),
          const SizedBox(height: 8),
          AppText(
            'Unable to load course materials.',
            style: theme.textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          AppText(
            _error ?? 'Unknown error.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _loadMaterials(),
            icon: const Icon(Icons.refresh),
            label: const AppText('Try Again'),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY STATE
  // --------------------------------------------------

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(
            Icons.picture_as_pdf_outlined,
            size: 42,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          AppText('No files uploaded yet', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          AppText(
            'Upload your first PDF lecture.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // MATERIALS LIST
  // --------------------------------------------------

  Widget _buildMaterialsList(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          'Uploaded Files (${_materials.length})',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        ..._materials.map((material) {
          final bool isDeleting = _deletingIds.contains(material.fileId);
          final bool isOpening = _openingIds.contains(material.fileId);
          final bool isBusy = isDeleting || isOpening;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              onTap: isBusy ? null : () => _openMaterial(material),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              leading: isOpening
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.picture_as_pdf_rounded,
                      color: colors.primary,
                      size: 30,
                    ),
              title: AppText(
                material.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: AppText(_formatFileSize(material.sizeBytes)),
              trailing: IconButton(
                tooltip: localizeUiText('Delete PDF'),
                onPressed: isBusy ? null : () => _deleteMaterial(material),
                icon: isDeleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.delete_outline_rounded,
                        color: colors.error,
                      ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
