import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/enum.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/toldya_stake_flow.dart';
import 'package:toldya/helper/topic_map.dart';
import 'package:toldya/helper/utility.dart';
import 'package:toldya/model/feed_model.dart';
import 'package:toldya/model/user.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:toldya/state/feed_state.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:toldya/widgets/ui/ui.dart';

/// Kaydırma yönü: sağa Evet, sola Hayır, Atla ise yukarı.
enum _DeckAction { yes, no, skip }

/// Hızlı akış: her seferde tek tahmin kartı. Sağa kaydırınca Evet, sola
/// kaydırınca Hayır puan ekranı açılır; Atla bir sonraki karta geçer.
class PredictionDeck extends StatefulWidget {
  const PredictionDeck({
    super.key,
    required this.items,
    required this.scaffoldKey,
    this.onNearEnd,
    this.onShowList,
  });

  final List<FeedModel> items;
  final GlobalKey<ScaffoldState> scaffoldKey;

  /// Destede az kart kalınca çağrılır (daha fazla tahmin yüklemek için).
  final VoidCallback? onNearEnd;

  /// "Liste" görünümüne geçiş.
  final VoidCallback? onShowList;

  @override
  State<PredictionDeck> createState() => _PredictionDeckState();
}

class _PredictionDeckState extends State<PredictionDeck>
    with SingleTickerProviderStateMixin {
  static const double _swipeThreshold = 96;

  /// Bu oturumda geçilen kartlar (anahtar). Liste yenilense de kaybolmaz.
  final Set<String> _passed = <String>{};

  late final AnimationController _controller;
  Animation<Offset>? _animation;
  Offset _drag = Offset.zero;
  bool _flying = false;
  bool _nearEndRequested = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 260))
      ..addListener(() {
        final a = _animation;
        if (a != null) setState(() => _drag = a.value);
      });
  }

  @override
  void didUpdateWidget(covariant PredictionDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _nearEndRequested = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<FeedModel> get _visible =>
      widget.items.where((m) => !_passed.contains(m.key ?? '')).toList();

  Future<void> _animateTo(Offset target, {Curve curve = Curves.easeOut}) async {
    _animation = Tween<Offset>(begin: _drag, end: target)
        .animate(CurvedAnimation(parent: _controller, curve: curve));
    await _controller.forward(from: 0);
  }

  Future<void> _complete(FeedModel model, _DeckAction action) async {
    if (_flying) return;
    _flying = true;
    final width = MediaQuery.sizeOf(context).width;
    final Offset target;
    switch (action) {
      case _DeckAction.yes:
        target = Offset(width * 1.4, _drag.dy + 40);
        break;
      case _DeckAction.no:
        target = Offset(-width * 1.4, _drag.dy + 40);
        break;
      case _DeckAction.skip:
        target = Offset(0, -MediaQuery.sizeOf(context).height);
        break;
    }
    HapticFeedback.selectionClick();
    await _animateTo(target, curve: Curves.easeIn);
    if (!mounted) return;
    setState(() {
      _passed.add(model.key ?? '');
      _drag = Offset.zero;
      _flying = false;
    });
    if (action == _DeckAction.skip) return;
    openToldyaStakeFlowWithFeedback(
      context: context,
      model: model,
      commentFlag: action == _DeckAction.yes
          ? AppIcon.evetCommentFlag
          : AppIcon.hayirCommentFlag,
      type: ToldyaType.Toldya,
      scaffoldKey: widget.scaffoldKey,
    );
  }

  void _onPanEnd(FeedModel model, DragEndDetails d) {
    final vx = d.velocity.pixelsPerSecond.dx;
    if (_drag.dx > _swipeThreshold || vx > 900) {
      _complete(model, _DeckAction.yes);
    } else if (_drag.dx < -_swipeThreshold || vx < -900) {
      _complete(model, _DeckAction.no);
    } else {
      _animateTo(Offset.zero, curve: Curves.easeOutBack);
    }
  }

  void _openDetail(FeedModel model) {
    if (!kEnablePostDetail) return;
    Provider.of<FeedState>(context, listen: false)
        .getpostDetailFromDatabase(model.key ?? '', model: model);
    Navigator.of(context).pushNamed('/FeedPostDetail/${model.key}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final visible = _visible;

    if (visible.length <= 3 && !_nearEndRequested && widget.onNearEnd != null) {
      _nearEndRequested = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => widget.onNearEnd?.call());
    }

    if (visible.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppEmptyState(
            icon: Icons.style_outlined,
            title: l10n.deckDoneTitle,
            subtitle: l10n.deckDoneSubtitle,
            actionLabel: l10n.deckRestart,
            onAction: () => setState(_passed.clear),
          ),
          if (widget.onShowList != null)
            TextButton(
                onPressed: widget.onShowList, child: Text(l10n.deckViewList)),
        ],
      );
    }

    final top = visible.first;
    final next = visible.length > 1 ? visible[1] : null;
    final width = MediaQuery.sizeOf(context).width;
    final progress = (_drag.dx / _swipeThreshold).clamp(-1.0, 1.0);
    final behindT = (_drag.distance / (_swipeThreshold * 1.5)).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (next != null)
                  Positioned.fill(
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - behindT)),
                      child: Transform.scale(
                        scale: 0.94 + 0.06 * behindT,
                        alignment: Alignment.bottomCenter,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: 0.55 + 0.45 * behindT,
                            child: DeckCard(
                                key: ValueKey('next-${next.key}'), model: next),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => _openDetail(top),
                    onPanUpdate: _flying
                        ? null
                        : (d) => setState(() => _drag += d.delta),
                    onPanEnd: _flying ? null : (d) => _onPanEnd(top, d),
                    child: Transform.translate(
                      offset: _drag,
                      child: Transform.rotate(
                        angle: (_drag.dx / width) * 0.35,
                        child: DeckCard(
                          key: ValueKey('top-${top.key}'),
                          model: top,
                          swipeProgress: progress,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.deckSwipeHint,
            style: AppType.body(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RoundAction(
                size: 72,
                label: l10n.no,
                foreground: AppColors.noText,
                border: AppColors.no,
                onTap: () => _complete(top, _DeckAction.no),
              ),
              const SizedBox(width: 22),
              _RoundAction(
                size: 52,
                label: l10n.deckSkip,
                foreground: AppColors.muted,
                background: AppColors.surface,
                border: AppColors.ruleStrong,
                fontSize: 12,
                onTap: () => _complete(top, _DeckAction.skip),
              ),
              const SizedBox(width: 22),
              _RoundAction(
                size: 72,
                label: l10n.yes,
                foreground: Colors.white,
                background: AppColors.yes,
                onTap: () => _complete(top, _DeckAction.yes),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Destedeki tek tahmin kartı. [swipeProgress] -1 (Hayır) ile 1 (Evet)
/// arasında; kaydırırken kenarlık ve damga rengini belirler.
class DeckCard extends StatelessWidget {
  const DeckCard({super.key, required this.model, this.swipeProgress = 0});

  final FeedModel model;
  final double swipeProgress;

  static String timeLeft(AppLocalizations l10n, String? endDate) {
    if (endDate == null || endDate.isEmpty) return '';
    final end = DateTime.tryParse(endDate)?.toLocal();
    if (end == null) return '';
    final d = end.difference(DateTime.now());
    if (d.isNegative) return l10n.predictionEnded;
    if (d.inDays > 0) return l10n.deckDaysLeft(d.inDays);
    if (d.inHours > 0) return l10n.deckHoursLeft(d.inHours);
    return l10n.deckMinutesLeft(math.max(1, d.inMinutes));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final yesTotal = sumOfVote(model.likeList ?? []);
    final noTotal = sumOfVote(model.unlikeList ?? []);
    final total = yesTotal + noTotal;
    final yesPct =
        total == 0 ? 50 : ((yesTotal / total) * 100).round().clamp(0, 100);
    final noPct = 100 - yesPct;
    final participants = <String>{
      ...(model.likeList ?? []).map((e) => e.userId),
      ...(model.unlikeList ?? []).map((e) => e.userId),
    }..remove('');
    final topicLabel = Topic.topicMap[model.topic ?? ''] ?? model.topic ?? '';
    final stampColor = swipeProgress >= 0 ? AppColors.yes : AppColors.no;
    final stampAlpha = swipeProgress.abs();
    final borderColor =
        Color.lerp(AppColors.ruleStrong, stampColor, stampAlpha)!;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: 1 + stampAlpha),
      ),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (topicLabel.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.tint,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        topicLabel,
                        style: AppType.body(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkSoft,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  const Spacer(),
                  Icon(Icons.schedule_rounded,
                      size: 15, color: AppColors.muted),
                  const SizedBox(width: 4),
                  Text(
                    timeLeft(l10n, model.endDate),
                    style: AppType.body(
                        fontSize: 12,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _Owner(model: model),
              const SizedBox(height: 14),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    model.description ?? '',
                    maxLines: 7,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.headline(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        height: 1.18),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${l10n.yes} $yesPct%',
                    style: AppType.headline(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.yesText),
                  ),
                  const Spacer(),
                  Text(
                    '$noPct% ${l10n.no}',
                    style: AppType.headline(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.noText),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _SplitBar(yesPct: yesPct),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.people_alt_outlined,
                      size: 15, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Text(
                    l10n.deckParticipants(
                        kmbGenerator(participants.length).trim()),
                    style: AppType.body(fontSize: 12, color: AppColors.muted),
                  ),
                  const Spacer(),
                  Text(
                    l10n.amountPlayed(kmbGenerator(total).trim()),
                    style: AppType.body(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ],
          ),
          if (stampAlpha > 0.05)
            Positioned(
              top: 0,
              left: swipeProgress > 0 ? 0 : null,
              right: swipeProgress < 0 ? 0 : null,
              child: Opacity(
                opacity: stampAlpha,
                child: Transform.rotate(
                  angle: swipeProgress > 0 ? -0.2 : 0.2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: Border.all(
                          color: swipeProgress > 0
                              ? AppColors.yesText
                              : AppColors.noText,
                          width: 3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      (swipeProgress > 0 ? l10n.yes : l10n.no).toUpperCase(),
                      style: AppType.headline(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: swipeProgress > 0
                            ? AppColors.yesText
                            : AppColors.noText,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Owner extends StatelessWidget {
  const _Owner({required this.model});

  final FeedModel model;

  @override
  Widget build(BuildContext context) {
    // Kartta kayıtlı sahip bilgisi varsa ek okuma yapma.
    final embedded = model.user;
    if (embedded != null &&
        (embedded.userName ?? embedded.displayName ?? '').isNotEmpty) {
      return _row(context, embedded);
    }
    return FutureBuilder<UserModel?>(
      future: Provider.of<AuthState>(context, listen: false)
          .getuserDetail(model.ownerId),
      builder: (context, snapshot) =>
          _row(context, snapshot.data ?? model.user),
    );
  }

  Widget _row(BuildContext context, UserModel? user) {
    final userId = user?.userId ?? '';
    final handle = formatHandle(user?.userName, user?.displayName);
    return Row(
      children: [
        if (userId.isNotEmpty)
          ClipOval(
            child: customProfileImage(
              context,
              (user?.profilePic ?? '').isEmpty ? null : user?.profilePic,
              userId: userId,
              height: 24,
            ),
          ),
        if (userId.isNotEmpty) const SizedBox(width: 8),
        Flexible(
          child: Text(
            handle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.inkSoft),
          ),
        ),
      ],
    );
  }
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.yesPct});

  final int yesPct;

  @override
  Widget build(BuildContext context) {
    final yesFlex = yesPct.clamp(1, 99);
    return SizedBox(
      height: 10,
      child: Row(
        children: [
          Expanded(
            flex: yesFlex,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.yes,
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(999)),
              ),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            flex: 100 - yesFlex,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.no,
                borderRadius:
                    const BorderRadius.horizontal(right: Radius.circular(999)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.size,
    required this.label,
    required this.foreground,
    required this.onTap,
    this.background = Colors.transparent,
    this.border,
    this.fontSize = 15,
  });

  final double size;
  final String label;
  final Color foreground;
  final Color background;
  final Color? border;
  final double fontSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: CircleBorder(
        side: border == null
            ? BorderSide.none
            : BorderSide(color: border!, width: 2),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Text(
              label,
              style: AppType.body(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
