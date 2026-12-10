import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/app_api.dart';
import 'common.dart';

/// Reasons a user can give when reporting AI-generated content (keys match the backend).
const reportReasons = <String, String>{
  'SEXUAL': 'Sexual or explicit content',
  'VIOLENCE': 'Violence or gore',
  'HATE': 'Hate or harassment',
  'SELF_HARM': 'Self-harm',
  'CHILD_SAFETY': 'Child safety concern',
  'MISINFORMATION': 'Misleading or deceptive',
  'IP': 'Copyright or impersonation',
  'OTHER': 'Something else',
};

/// Opens a bottom sheet to report offensive AI-generated content.
/// [targetType] is VIDEO, IMAGE, SCRIPT or CHAT_MESSAGE.
Future<void> showReportSheet(
  BuildContext context, {
  required String targetType,
  String? targetId,
}) async {
  final api = context.read<AppApi>();
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) =>
        _ReportSheet(api: api, targetType: targetType, targetId: targetId),
  );
  if (sent == true && context.mounted) {
    showMessage(context, 'Thanks for reporting this. Our team will review it.');
  }
}

/// A small "Report" icon button that opens [showReportSheet].
class ReportButton extends StatelessWidget {
  const ReportButton({
    super.key,
    required this.targetType,
    this.targetId,
    this.color,
    this.size = 18,
  });

  final String targetType;
  final String? targetId;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Report content',
    visualDensity: VisualDensity.compact,
    icon: Icon(Icons.flag_outlined, size: size, color: color),
    onPressed: () =>
        showReportSheet(context, targetType: targetType, targetId: targetId),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.api,
    required this.targetType,
    this.targetId,
  });

  final AppApi api;
  final String targetType;
  final String? targetId;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String? _reason;
  final _details = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.reportContent(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: reason,
        details: _details.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = errorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Report this content',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Tell us what is wrong. Reports are private and reviewed by our team.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v),
              child: Column(
                children: [
                  for (final entry in reportReasons.entries)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: entry.key,
                      title: Text(entry.value),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _details,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              decoration: const InputDecoration(
                hintText: 'Add details (optional)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Notice(message: _error!),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _reason == null || _sending ? null : _submit,
              child: Text(_sending ? 'Sending…' : 'Send report'),
            ),
          ],
        ),
      ),
    );
  }
}
