import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';

/// Admin: itiraz eşiğini aşıp incelemeye düşen tahminler (disputeStatus == "review").
/// Admin her biri için gerekçeli olarak sonucu onaylar ya da tersine çevirir (adminReviewDispute).
///
/// Not: Sorgu `toldya` altında `disputeStatus` indeksini kullanır; RTDB kurallarına
/// `".indexOn": ["disputeStatus"]` eklenmezse istemci tüm düğümü indirip filtreler.
class AdminDisputeReviewSection extends StatefulWidget {
  const AdminDisputeReviewSection({super.key});

  @override
  State<AdminDisputeReviewSection> createState() => _AdminDisputeReviewSectionState();
}

class _AdminDisputeReviewSectionState extends State<AdminDisputeReviewSection> {
  static const Color _surface = Color(0xFF252530);
  static const Color _border = Color(0xFF2C2C38);
  static const Color _success = Color(0xFF2ED573);
  static const Color _danger = Color(0xFFFF6B6B);

  final Map<String, TextEditingController> _notes = {};
  final Set<String> _busy = {};
  String? _message;

  late final Stream<DatabaseEvent> _stream = FirebaseDatabase.instance
      .ref('toldya')
      .orderByChild('disputeStatus')
      .equalTo('review')
      .onValue;

  @override
  void dispose() {
    for (final c in _notes.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _note(String id) => _notes.putIfAbsent(id, () => TextEditingController());

  Future<void> _decide(String id, String decision, AppLocalizations l10n) async {
    setState(() {
      _busy.add(id);
      _message = null;
    });
    try {
      await FirebaseFunctions.instance.httpsCallable('adminReviewDispute').call(<String, dynamic>{
        'toldyaId': id,
        'decision': decision,
        'note': _note(id).text.trim(),
      });
      if (mounted) setState(() => _message = l10n.adminDisputeDone);
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => _message = e.message ?? e.code);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return StreamBuilder<DatabaseEvent>(
      stream: _stream,
      builder: (context, snap) {
        final value = snap.data?.snapshot.value;
        final items = <MapEntry<String, Map>>[];
        if (value is Map) {
          value.forEach((k, v) {
            if (v is Map) items.add(MapEntry(k.toString(), v));
          });
        }
        return Container(
          margin: const EdgeInsets.only(top: 12, bottom: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: items.isEmpty ? _border : _danger.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${l10n.adminDisputeReviewTitle} (${items.length})',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              if (_message != null) ...[
                const SizedBox(height: 6),
                Text(_message!, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
              ],
              const SizedBox(height: 8),
              if (items.isEmpty)
                Text(l10n.adminDisputeReviewEmpty,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12))
              else
                ...items.map((e) => _tile(e.key, e.value, l10n)),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(String id, Map t, AppLocalizations l10n) {
    final result = t['feedResult'] == FeedResult.feedResultlike ? l10n.yes : l10n.no;
    final disputes = t['disputes'] is Map ? (t['disputes'] as Map) : const {};
    final busy = _busy.contains(id);
    final canSubmit = !busy && _note(id).text.trim().length >= 10;
    final muted = TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12, height: 1.3);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text((t['description'] ?? '-').toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(l10n.resolutionResultLabel(result), style: muted),
          if (t['resolutionNote'] != null) Text('${l10n.resolutionNoteLabel}: ${t['resolutionNote']}', style: muted),
          if (t['resolutionSourceUrl'] != null) Text('${l10n.resolutionSourceLabel}: ${t['resolutionSourceUrl']}', style: muted),
          const SizedBox(height: 6),
          Text(l10n.resolutionDisputeCount(disputes.length), style: muted.copyWith(fontWeight: FontWeight.w700)),
          ...disputes.values.whereType<Map>().map((d) => Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('• ${d['reason'] ?? ''}', style: muted),
              )),
          const SizedBox(height: 8),
          TextField(
            controller: _note(id),
            minLines: 1,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: l10n.adminDisputeReviewNoteHint,
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _success, foregroundColor: Colors.white),
                  onPressed: canSubmit ? () => _decide(id, 'uphold', l10n) : null,
                  child: Text(l10n.adminDisputeUphold),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _danger,
                    side: const BorderSide(color: _danger),
                  ),
                  onPressed: canSubmit ? () => _decide(id, 'overturn', l10n) : null,
                  child: Text(l10n.adminDisputeOverturn),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
