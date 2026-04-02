import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'design_system.dart';
import 'documents_repository.dart';
import 'models.dart';

class DocumentUploadCard extends StatefulWidget {
  const DocumentUploadCard({
    super.key,
    required this.document,
    required this.notesEnabled,
    required this.uploadEnabled,
    required this.isUploading,
    required this.uploadProgress,
    required this.uploadError,
    required this.onStatusChanged,
    required this.onSaveNotes,
    required this.onUpload,
    required this.onDeleteFile,
  });

  final AdmissionDocumentRecord document;
  final bool notesEnabled;
  final bool uploadEnabled;
  final bool isUploading;
  final double uploadProgress;
  final String? uploadError;
  final ValueChanged<DocumentStatus> onStatusChanged;
  final ValueChanged<String> onSaveNotes;
  final VoidCallback onUpload;
  final VoidCallback onDeleteFile;

  @override
  State<DocumentUploadCard> createState() => _DocumentUploadCardState();
}

class _DocumentUploadCardState extends State<DocumentUploadCard> {
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.document.notes);
  }

  @override
  void didUpdateWidget(covariant DocumentUploadCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.notes != widget.document.notes &&
        widget.document.notes != _notesController.text) {
      _notesController.text = widget.document.notes;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _viewFile() async {
    final fileUrl = widget.document.fileUrl;
    if (fileUrl.isEmpty) {
      return;
    }
    if (_isImageFile(widget.document.fileName)) {
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) {
          return Dialog(
            backgroundColor: AppColors.surface,
            child: InteractiveViewer(
              child: Image.network(
                fileUrl,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Image preview is not available right now.',
                      style: AppText.body.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      );
      return;
    }

    final uri = Uri.tryParse(fileUrl);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.document;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      document.name,
                      style: AppText.title.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(document.category, style: AppText.body),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: _documentStatusLabel(document.status),
                color: _documentStatusColor(document.status),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DocumentMetaChip(label: 'Type', value: document.documentType),
              _DocumentMetaChip(
                label: 'File',
                value: document.fileName.isEmpty
                    ? 'Not uploaded'
                    : document.fileName,
                color: document.hasUploadedFile
                    ? AppColors.accent
                    : AppColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<DocumentStatus>(
            key: ValueKey(
              'document-status-${document.documentType}-${document.status.name}',
            ),
            initialValue: document.status,
            isExpanded: true,
            decoration: _documentInputDecoration('Status'),
            dropdownColor: AppColors.surface,
            items: const [
              DropdownMenuItem<DocumentStatus>(
                value: DocumentStatus.notStarted,
                child: Text('Not started'),
              ),
              DropdownMenuItem<DocumentStatus>(
                value: DocumentStatus.inProgress,
                child: Text('Preparing'),
              ),
              DropdownMenuItem<DocumentStatus>(
                value: DocumentStatus.uploaded,
                child: Text('Uploaded'),
              ),
              DropdownMenuItem<DocumentStatus>(
                value: DocumentStatus.approved,
                child: Text('Completed'),
              ),
            ],
            onChanged: (value) {
              if (value == null) {
                return;
              }
              widget.onStatusChanged(value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            enabled: widget.notesEnabled,
            maxLines: 3,
            decoration: _documentInputDecoration(
              'Notes',
              hint: widget.notesEnabled
                  ? 'Add reminders, translation notes, or document requests.'
                  : 'Connect Firebase to sync notes for this document.',
            ),
          ),
          if (widget.isUploading) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: widget.uploadProgress > 0 ? widget.uploadProgress : null,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.uploadProgress > 0
                  ? 'Uploading ${(widget.uploadProgress * 100).round()}%'
                  : 'Uploading...',
              style: AppText.body.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (widget.uploadError != null && widget.uploadError!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              widget.uploadError!,
              style: AppText.body.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (widget.notesEnabled)
                SecondaryAction(
                  label: 'Save notes',
                  icon: Icons.notes_rounded,
                  onTap: () => widget.onSaveNotes(_notesController.text),
                ),
              GradientButton(
                label: document.hasUploadedFile
                    ? 'Replace file'
                    : 'Upload file',
                small: true,
                icon: Icons.cloud_upload_rounded,
                onTap: widget.uploadEnabled && !widget.isUploading
                    ? widget.onUpload
                    : null,
              ),
              if (document.hasUploadedFile)
                SecondaryAction(
                  label: 'View file',
                  icon: Icons.open_in_new_rounded,
                  onTap: _viewFile,
                ),
              if (document.hasUploadedFile)
                SecondaryAction(
                  label: 'Delete file',
                  icon: Icons.delete_outline_rounded,
                  onTap: widget.onDeleteFile,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

InputDecoration _documentInputDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: AppColors.surface,
    labelStyle: const TextStyle(color: AppColors.textSecondary),
    hintStyle: const TextStyle(color: AppColors.textMuted),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.primary),
    ),
  );
}

class _DocumentMetaChip extends StatelessWidget {
  const _DocumentMetaChip({
    required this.label,
    required this.value,
    this.color = AppColors.primary,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label.toUpperCase(), style: AppText.label),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

String _documentStatusLabel(DocumentStatus status) {
  switch (status) {
    case DocumentStatus.notStarted:
      return 'Not started';
    case DocumentStatus.inProgress:
      return 'Preparing';
    case DocumentStatus.uploaded:
      return 'Uploaded';
    case DocumentStatus.approved:
      return 'Completed';
    case DocumentStatus.needsCorrection:
      return 'Needs correction';
  }
}

Color _documentStatusColor(DocumentStatus status) {
  switch (status) {
    case DocumentStatus.notStarted:
      return AppColors.warning;
    case DocumentStatus.inProgress:
      return AppColors.primary;
    case DocumentStatus.uploaded:
      return AppColors.accent;
    case DocumentStatus.approved:
      return AppColors.success;
    case DocumentStatus.needsCorrection:
      return AppColors.error;
  }
}

bool _isImageFile(String fileName) {
  final lower = fileName.toLowerCase();
  return lower.endsWith('.png') ||
      lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.webp');
}
