import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/model/feed_model.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:toldya/helper/analytics_events.dart';

/// Tahmin detayında şeffaf sonuçlandırma paneli (U2):
/// sahibinin yazdığı kriter, admin'in sonucu + gerekçesi + kaynağı, itiraz penceresi ve itiraz butonu.
class ResolutionPanel extends StatefulWidget {
  const ResolutionPanel({super.key, required this.model});

  final FeedModel model;

  @override
  State<ResolutionPanel> createState() => _ResolutionPanelState();
}

class _ResolutionPanelState extends State<ResolutionPanel> {
  bool _sending = false;
  bool _justDisputed = false;

  FeedModel get m => widget.model;

  bool get _isResolved =>
      m.feedResult == FeedResult.feedResultlike ||
      m.feedResult == FeedResult.feedResultunLike;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasCriteria = (m.resolutionCriteria ?? '').trim().isNotEmpty;
    final isCancelled = m.statu == Statu.statusCancelled;
    if (!hasCriteria && !_isResolved && !isCancelled) return const SizedBox.shrink();

    final userId = Provider.of<AuthState>(context, listen: false).userId;
    final children = <Widget>[
      Text(
        l10n.resolutionPanelTitle,
        style: TextStyle(
          color: MockupDesign.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ];

    if (hasCriteria) {
      children.addAll([
        const SizedBox(height: 10),
        _label(l10n.resolutionCriteriaLabel),
        _body(m.resolutionCriteria!.trim()),
        if ((m.resolutionCriteriaSourceUrl ?? '').isNotEmpty)
          _link(l10n.resolutionSourceLabel, m.resolutionCriteriaSourceUrl!),
      ]);
    }

    if (isCancelled) {
      children.addAll([
        const SizedBox(height: 12),
        _status(Icons.undo, l10n.resolutionCancelledTitle, MockupDesign.textPrimary),
        const SizedBox(height: 6),
        _body(m.refundDone == false
            ? l10n.resolutionCancelledRefundPending
            : l10n.resolutionCancelledInfo),
      ]);
    } else if (!_isResolved) {
      children.addAll([
        const SizedBox(height: 8),
        Text(
          l10n.resolutionPendingInfo,
          style: TextStyle(color: MockupDesign.textSecondary, fontSize: 12),
        ),
      ]);
    } else {
      final yes = m.feedResult == FeedResult.feedResultlike;
      children.addAll([
        const SizedBox(height: 12),
        Text(
          l10n.resolutionResultLabel(yes ? l10n.yes : l10n.no),
          style: TextStyle(
            color: yes ? AppColors.yesText : AppColors.noText,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        if (m.resolutionSource == 'ai_agent') ...[
          const SizedBox(height: 4),
          Text(
            l10n.resolutionByAiAgent,
            style: TextStyle(color: MockupDesign.textSecondary, fontSize: 12),
          ),
        ],
        if ((m.resolutionNote ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          _label(l10n.resolutionNoteLabel),
          _body(m.resolutionNote!),
        ],
        if ((m.resolutionSourceUrl ?? '').isNotEmpty)
          _link(l10n.resolutionSourceLabel, m.resolutionSourceUrl!),
        ..._disputeSection(l10n, userId),
      ]);
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MockupDesign.card.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(MockupDesign.cardRadius),
        border: Border.all(color: MockupDesign.cardBorder.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  List<Widget> _disputeSection(AppLocalizations l10n, String userId) {
    final out = <Widget>[const SizedBox(height: 12)];
    final count = m.disputeCount ?? (m.disputedByUserIds?.length ?? 0);
    switch (m.disputeStatus) {
      case 'review':
        out.add(_status(Icons.hourglass_top, l10n.resolutionDisputeUnderReview, AppColors.noText));
        break;
      case 'upheld':
        out.add(_status(Icons.verified, l10n.resolutionDisputeUpheld, AppNeon.green));
        break;
      case 'overturned':
        out.add(_status(Icons.swap_horiz, l10n.resolutionDisputeOverturned, AppColors.noText));
        break;
      default:
        if (m.isDisputeWindowOpen()) {
          out.add(_status(Icons.timer_outlined,
              l10n.resolutionDisputeWindowOpen(_remaining()), MockupDesign.textSecondary));
        }
    }
    if ((m.disputeReviewNote ?? '').isNotEmpty) {
      out.addAll([
        const SizedBox(height: 6),
        _label(l10n.resolutionReviewNoteLabel),
        _body(m.disputeReviewNote!),
      ]);
    }
    if (count > 0) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(l10n.resolutionDisputeCount(count),
            style: TextStyle(color: MockupDesign.textSecondary, fontSize: 12)),
      ));
    }

    final alreadyDisputed =
        _justDisputed || (m.disputedByUserIds ?? const []).contains(userId);
    if (alreadyDisputed && m.isParticipant(userId)) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(l10n.disputed,
            style: TextStyle(color: AppColors.noText, fontWeight: FontWeight.w600)),
      ));
    } else if (m.canDispute(userId)) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          onPressed: _sending ? null : () => _openDisputeDialog(l10n),
          icon: _sending
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.flag_outlined, size: 18),
          label: Text(l10n.dispute),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.noText,
            side: BorderSide(color: AppColors.noText.withValues(alpha: 0.6)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
          ),
        ),
      ));
    }
    return out;
  }

  String _remaining() {
    final end = DateTime.tryParse(m.disputeWindowEndsAt ?? '');
    if (end == null) return '';
    final d = end.toUtc().difference(DateTime.now().toUtc());
    if (d.isNegative) return '0 dk';
    if (d.inHours >= 1) return '${d.inHours} s ${d.inMinutes.remainder(60)} dk';
    return '${d.inMinutes} dk';
  }

  Future<void> _openDisputeDialog(AppLocalizations l10n) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.disputeDialogTitle),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 300,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) => setLocal(() {}),
            decoration: InputDecoration(hintText: l10n.disputeDialogHint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: controller.text.trim().length < 5
                  ? null
                  : () => Navigator.of(ctx, rootNavigator: true).pop(controller.text.trim()),
              child: Text(l10n.dispute),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;

    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirebaseFunctions.instance
          .httpsCallable('disputeToldya')
          .call(<String, dynamic>{'toldyaId': m.key, 'reason': reason});
      if (!mounted) return;
      setState(() => _justDisputed = true);
      AnalyticsEvents.disputeSubmitted();
      messenger.showSnackBar(SnackBar(content: Text(l10n.disputeRecorded)));
    } on FirebaseFunctionsException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message ?? e.code)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(text,
            style: TextStyle(
                color: MockupDesign.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
      );

  Widget _body(String text) => Text(text,
      style: TextStyle(color: MockupDesign.textPrimary, fontSize: 14, height: 1.35));

  Widget _status(IconData icon, String text, Color color) => Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: TextStyle(color: color, fontSize: 13))),
        ],
      );

  Widget _link(String label, String url) {
    final uri = Uri.tryParse(url);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        onTap: uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')
            ? null
            : () => launchUrl(uri, mode: LaunchMode.externalApplication),
        child: Row(
          children: [
            Icon(Icons.link, size: 16, color: AppNeon.green),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '$label: ${uri?.host ?? url}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppNeon.green, fontSize: 13, decoration: TextDecoration.underline),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
