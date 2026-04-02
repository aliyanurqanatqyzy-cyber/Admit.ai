import 'package:flutter/material.dart';

import 'app_state.dart';
import 'deadlines_repository.dart';
import 'design_system.dart';
import 'models.dart';

class DeadlinesScreen extends StatefulWidget {
  const DeadlinesScreen({super.key});

  @override
  State<DeadlinesScreen> createState() => _DeadlinesScreenState();
}

class _DeadlinesScreenState extends State<DeadlinesScreen> {
  static const DeadlinesRepository _deadlinesRepository = DeadlinesRepository();

  Stream<DeadlinesSnapshot>? _deadlinesStream;
  String _streamKey = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    final nextKey = [
      state.profile.remoteDocumentId,
      state.profile.accountEmail,
      state.deadlines.length.toString(),
    ].join('|');
    if (_deadlinesStream == null || _streamKey != nextKey) {
      _streamKey = nextKey;
      _deadlinesStream = _deadlinesRepository.watchDeadlines(state);
    }
  }

  Future<void> _openEditor({
    DeadlineRecord? existing,
    required DeadlinesSnapshot snapshot,
    required AppState state,
  }) async {
    final result = await showModalBottomSheet<DeadlineRecord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _DeadlineEditorSheet(existing: existing),
    );
    if (result == null) {
      return;
    }

    if (snapshot.usingFirestoreData &&
        snapshot.userId != null &&
        snapshot.userId!.isNotEmpty) {
      final saved = await _deadlinesRepository.saveDeadline(
        userId: snapshot.userId!,
        deadline: result,
      );
      if (!mounted) {
        return;
      }
      _showMessage(saved ? 'Deadline saved' : 'Unable to save deadline');
      return;
    }

    state.addOrUpdateDeadline(
      DeadlineItem(
        id: result.documentId,
        title: result.title,
        date: result.date,
        completed: result.isCompleted,
        reminderLabel: result.reminderLabel,
      ),
    );
    _showMessage('Deadline saved locally');
  }

  Future<void> _toggleCompleted({
    required DeadlinesSnapshot snapshot,
    required AppState state,
    required DeadlineRecord deadline,
    required bool completed,
  }) async {
    final updated = deadline.copyWith(
      status: completed
          ? DeadlineEntryStatus.completed
          : DeadlineEntryStatus.upcoming,
    );

    if (snapshot.usingFirestoreData &&
        snapshot.userId != null &&
        snapshot.userId!.isNotEmpty) {
      final saved = await _deadlinesRepository.saveDeadline(
        userId: snapshot.userId!,
        deadline: updated,
      );
      if (!mounted) {
        return;
      }
      _showMessage(
        saved ? 'Deadline updated' : 'Unable to update deadline right now',
      );
      return;
    }

    state.addOrUpdateDeadline(
      DeadlineItem(
        id: deadline.documentId,
        title: deadline.title,
        date: deadline.date,
        completed: completed,
        reminderLabel: deadline.reminderLabel,
      ),
    );
    _showMessage('Deadline updated locally');
  }

  Future<void> _deleteDeadline({
    required DeadlinesSnapshot snapshot,
    required AppState state,
    required DeadlineRecord deadline,
  }) async {
    if (snapshot.usingFirestoreData) {
      final deleted = await _deadlinesRepository.deleteDeadline(
        deadline.documentId,
      );
      if (!mounted) {
        return;
      }
      _showMessage(
        deleted ? 'Deadline removed' : 'Unable to remove deadline right now',
      );
      return;
    }

    state.removeDeadline(deadline.documentId);
    _showMessage('Deadline removed locally');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final snapshot =
              await _deadlinesStream?.first ??
              DeadlinesSnapshot.fromLocal(state);
          if (!mounted) {
            return;
          }
          await _openEditor(snapshot: snapshot, state: state);
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('Add deadline'),
      ),
      body: SafeArea(
        child: StreamBuilder<DeadlinesSnapshot>(
          stream: _deadlinesStream,
          initialData: DeadlinesSnapshot.fromLocal(state),
          builder: (context, snapshot) {
            final deadlinesSnapshot = snapshot.data?.usingFirestoreData == true
                ? snapshot.data!
                : DeadlinesSnapshot.fromLocal(state);
            final nextDeadline = deadlinesSnapshot.nextDeadline;

            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
              children: [
                ScreenHeader(
                  title: 'Deadlines',
                  subtitle:
                      'Track upcoming applications, scholarships, tests, and visa reminders in one practical view.',
                  onBack: () => Navigator.of(context).pop(),
                  trailing: SecondaryAction(
                    label: 'Notifications',
                    icon: Icons.notifications_rounded,
                    onTap: () => Navigator.pushNamed(context, '/notifications'),
                  ),
                ),
                const SizedBox(height: 18),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Next deadline', style: AppText.title),
                      const SizedBox(height: 10),
                      Text(
                        nextDeadline == null
                            ? 'No deadline added yet'
                            : nextDeadline.title,
                        style: AppText.headline.copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        nextDeadline == null
                            ? 'Add your first deadline so AdmitPath can remind you in time.'
                            : '${_formatDate(nextDeadline.date)} • ${nextDeadline.type.label}',
                        style: AppText.body,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          StatusBadge(
                            label: deadlinesSnapshot.usingFirestoreData
                                ? 'Live sync'
                                : 'Local preview',
                            color: deadlinesSnapshot.usingFirestoreData
                                ? AppColors.accent
                                : AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          StatusBadge(
                            label:
                                '${deadlinesSnapshot.deadlines.where((item) => !item.isCompleted).length} upcoming',
                            color: AppColors.warning,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (deadlinesSnapshot.deadlines.isEmpty)
                  const GlassCard(child: _EmptyDeadlineState())
                else
                  ...deadlinesSnapshot.deadlines.map(
                    (deadline) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _DeadlineCard(
                        deadline: deadline,
                        onEdit: () => _openEditor(
                          existing: deadline,
                          snapshot: deadlinesSnapshot,
                          state: state,
                        ),
                        onDelete: () => _deleteDeadline(
                          snapshot: deadlinesSnapshot,
                          state: state,
                          deadline: deadline,
                        ),
                        onToggleCompleted: (completed) => _toggleCompleted(
                          snapshot: deadlinesSnapshot,
                          state: state,
                          deadline: deadline,
                          completed: completed,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DeadlineCard extends StatelessWidget {
  const _DeadlineCard({
    required this.deadline,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleCompleted,
  });

  final DeadlineRecord deadline;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggleCompleted;

  @override
  Widget build(BuildContext context) {
    final urgency = _urgency(deadline);

    return GlassCard(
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
                    Text(deadline.title, style: AppText.title),
                    const SizedBox(height: 6),
                    Text(
                      deadline.description.isEmpty
                          ? 'No description added yet.'
                          : deadline.description,
                      style: AppText.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StatusBadge(label: urgency.label, color: urgency.color),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              InfoPill(label: 'Type', value: deadline.type.label),
              InfoPill(label: 'Date', value: _formatDate(deadline.date)),
              InfoPill(
                label: 'Reminder',
                value: deadline.reminderLabel.isEmpty
                    ? 'No reminder'
                    : deadline.reminderLabel,
                highlightColor: AppColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Checkbox(
                value: deadline.isCompleted,
                onChanged: (value) => onToggleCompleted(value ?? false),
                activeColor: AppColors.accent,
              ),
              const Expanded(
                child: Text(
                  'Mark completed',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
              ),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Edit'),
              ),
              TextButton.icon(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeadlineEditorSheet extends StatefulWidget {
  const _DeadlineEditorSheet({this.existing});

  final DeadlineRecord? existing;

  @override
  State<_DeadlineEditorSheet> createState() => _DeadlineEditorSheetState();
}

class _DeadlineEditorSheetState extends State<_DeadlineEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _reminderController;
  late DateTime _selectedDate;
  late AdmissionDeadlineType _selectedType;
  late bool _completed;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _reminderController = TextEditingController(
      text: existing?.reminderLabel ?? '',
    );
    _selectedDate =
        existing?.date ?? DateTime.now().add(const Duration(days: 7));
    _selectedType = existing?.type ?? AdmissionDeadlineType.application;
    _completed = existing?.isCompleted ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _reminderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  widget.existing == null ? 'Add deadline' : 'Edit deadline',
                  style: AppText.headline.copyWith(fontSize: 24),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _titleController,
                  decoration: _sheetInputDecoration('Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: _sheetInputDecoration('Description'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<AdmissionDeadlineType>(
                  initialValue: _selectedType,
                  decoration: _sheetInputDecoration('Type'),
                  items: AdmissionDeadlineType.values
                      .map(
                        (type) => DropdownMenuItem(
                          value: type,
                          child: Text(type.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedType = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reminderController,
                  decoration: _sheetInputDecoration(
                    'Reminder label',
                    hint: 'Example: Remind me 3 days before',
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Due date', style: AppText.label),
                            const SizedBox(height: 6),
                            Text(
                              _formatDate(_selectedDate),
                              style: AppText.title.copyWith(fontSize: 18),
                            ),
                          ],
                        ),
                      ),
                      SecondaryAction(
                        label: 'Pick date',
                        icon: Icons.calendar_month_rounded,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 30),
                            ),
                            lastDate: DateTime.now().add(
                              const Duration(days: 3650),
                            ),
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  value: _completed,
                  onChanged: (value) => setState(() => _completed = value),
                  activeThumbColor: AppColors.accent,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Already completed',
                    style: TextStyle(color: AppColors.textPrimary),
                  ),
                  subtitle: const Text(
                    'Turn this on if the deadline or reminder is already done.',
                    style: AppText.body,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: GradientButton(
                    label: widget.existing == null
                        ? 'Save deadline'
                        : 'Save changes',
                    icon: Icons.check_rounded,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a deadline title first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.of(context).pop(
      DeadlineRecord(
        documentId:
            widget.existing?.documentId ??
            'deadline_${DateTime.now().microsecondsSinceEpoch}',
        userId: widget.existing?.userId ?? '',
        title: title,
        description: _descriptionController.text.trim(),
        date: _selectedDate,
        type: _selectedType,
        status: _completed
            ? DeadlineEntryStatus.completed
            : DeadlineEntryStatus.upcoming,
        reminderLabel: _reminderController.text.trim(),
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
      ),
    );
  }
}

class _EmptyDeadlineState extends StatelessWidget {
  const _EmptyDeadlineState();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.calendar_month_rounded,
          color: AppColors.textSecondary,
          size: 28,
        ),
        const SizedBox(height: 10),
        Text('No deadlines yet', style: AppText.title.copyWith(fontSize: 18)),
        const SizedBox(height: 6),
        const Text(
          'Add application, scholarship, language-test, or visa reminders so AdmitPath can keep you ahead of the next important date.',
          style: AppText.body,
        ),
      ],
    );
  }
}

class _Urgency {
  const _Urgency({required this.label, required this.color});

  final String label;
  final Color color;
}

_Urgency _urgency(DeadlineRecord deadline) {
  if (deadline.isCompleted) {
    return const _Urgency(label: 'Completed', color: AppColors.accent);
  }

  final daysLeft = deadline.date.difference(DateTime.now()).inDays;
  if (daysLeft < 0) {
    return const _Urgency(label: 'Overdue', color: AppColors.error);
  }
  if (daysLeft == 0) {
    return const _Urgency(label: 'Today', color: AppColors.warning);
  }
  if (daysLeft <= 3) {
    return const _Urgency(label: 'Soon', color: AppColors.accentOrange);
  }
  return const _Urgency(label: 'Upcoming', color: AppColors.primary);
}

String _formatDate(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[value.month - 1]} ${value.day}, ${value.year}';
}

InputDecoration _sheetInputDecoration(String label, {String? hint}) {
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
