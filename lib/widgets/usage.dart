import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../state/auth_controller.dart';
import '../theme.dart';
import 'common.dart';

/// "2 images left", "1 video left". Null when the allowance is unlimited.
String? allowanceLeft(Allowance a, String one, String many) {
  if (!a.limited) return null;
  final n = a.remaining ?? 0;
  return n == 1 ? '1 $one left' : '$n $many left';
}

String resetsLabel(FreeTierUsage usage) {
  final at = usage.resetsAt;
  if (at == null) return 'Resets daily';
  return 'Resets at ${DateFormat.jm().format(at)}';
}

/// Today's free plan allowance: AI messages, images and videos.
class FreePlanCard extends StatelessWidget {
  const FreePlanCard({super.key, required this.usage, this.framed = true});

  /// Null until loaded (or offline): the plan shows without the numbers.
  final FreeTierUsage? usage;

  /// Draws the card surface; off when shown inside a sheet.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final usage = this.usage;
    final maxSec = usage?.maxVideoSeconds;
    final limited = usage?.limitsApply ?? true;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel('Your plan'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text('Free', style: text.headlineSmall),
                  ),
                ],
              ),
            ),
            if (usage != null)
              StatusPill(label: resetsLabel(usage), color: scheme.primary),
          ],
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            limited
                ? 'Free during early access, with a daily allowance.'
                : 'No daily limits apply to this account.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
        if (usage != null && usage.limitsApply) ...[
          const SizedBox(height: 18),
          _AllowanceRow(label: 'AI chat messages', allowance: usage.chat),
          const SizedBox(height: 14),
          _AllowanceRow(label: 'Images', allowance: usage.images),
          const SizedBox(height: 14),
          _AllowanceRow(
            label: maxSec == null ? 'Videos' : 'Videos (up to ${maxSec}s)',
            allowance: usage.videos,
          ),
        ],
      ],
    );

    if (!framed) return body;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: body,
    );
  }
}

class _AllowanceRow extends StatelessWidget {
  const _AllowanceRow({required this.label, required this.allowance});

  final String label;
  final Allowance allowance;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final limit = allowance.limit ?? 0;
    final used = allowance.used.clamp(0, limit);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '$used of $limit used',
                style: TextStyle(
                  color: allowance.exhausted
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SlimProgress(value: limit == 0 ? 1 : used / limit, height: 6),
        ],
      ),
    );
  }
}

/// Opens today's allowance in a bottom sheet, refreshing it first.
Future<void> showUsageSheet(BuildContext context) {
  final auth = context.read<AuthController>();
  auth.refreshUsage();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final usage = context.watch<AuthController>().usage;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: usage == null
              ? const SizedBox(
                  height: 160,
                  child: Center(child: CircularProgressIndicator()),
                )
              : FreePlanCard(usage: usage, framed: false),
        ),
      );
    },
  );
}

/// Compact header pill: plan name or what is left, opens the allowance sheet.
class UsagePill extends StatelessWidget {
  const UsagePill({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(Radii.sm),
      onTap: onTap ?? () => showUsageSheet(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.sm),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}
