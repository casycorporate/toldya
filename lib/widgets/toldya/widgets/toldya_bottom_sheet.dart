import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:toldya/generated/l10n/app_localizations.dart';
import 'package:toldya/helper/constant.dart';
import 'package:toldya/helper/enum.dart';
import 'package:toldya/helper/theme.dart';
import 'package:toldya/helper/utility.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:toldya/model/feed_model.dart';
import 'package:toldya/state/auth_state.dart';
import 'package:toldya/state/feed_state.dart';
import 'package:toldya/widgets/custom_widgets.dart';
import 'package:provider/provider.dart';

const Color _kToldyaSheetBackground = AppColors.surface;

class ToldyaBottomSheet {
  Widget toldyaOptionIcon(BuildContext context,
      {required FeedModel model,
      required ToldyaType type,
      required GlobalKey<ScaffoldState> scaffoldKey}) {
    return customInkWell(
        radius: BorderRadius.circular(AppRadius.card),
        context: context,
        onPressed: () {
          _openbottomSheet(context,
              type: type, model: model, scaffoldKey: scaffoldKey);
        },
        child: Container(
          width: 25,
          height: 25,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.more_horiz,
            size: 24,
            color: AppColor.lightGrey,
          ),
        ));
  }

  static const Color _sheetBackground = _kToldyaSheetBackground;

  void _openbottomSheet(BuildContext context,
      {required ToldyaType type,
      required FeedModel model,
      required GlobalKey<ScaffoldState> scaffoldKey}) async {
    HapticFeedback.lightImpact();
    await showModalBottomSheet(
      backgroundColor: Colors.transparent,
      context: context,
      builder: (sheetContext) {
        return Container(
          width: fullWidth(sheetContext),
          decoration: BoxDecoration(
            color: _sheetBackground,
            // Manşet: köşesiz, üstte kalın mürekkep çizgi (radius + tek kenar
            // border Flutter'da birlikte kullanılamıyor).
            border: Border(top: BorderSide(color: AppColors.ink, width: 2)),
          ),
          child: SafeArea(
            top: false,
            child: _ToldyaActionSheetContent(
              model: model,
              type: type,
              scaffoldKey: scaffoldKey,
              parentContext: context,
            ),
          ),
        );
      },
    );
  }

  void openRetoldyabottomSheet(int commentFlag, BuildContext context,
      {required ToldyaType type,
      required FeedModel model,
      required GlobalKey<ScaffoldState> scaffoldKey}) async {
    HapticFeedback.lightImpact();
    await showModalBottomSheet(
      backgroundColor: Colors.transparent,
      context: context,
      isScrollControlled: true,
      builder: (context) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: fullHeight(context) * 0.9),
            child: StakeSheet(model: model, commentFlag: commentFlag),
          ),
        );
      },
    );
  }

  static const Color _contentDestructiveColor = AppColors.danger;
  static const Color _contentSheetBackground = AppColors.surface;
}

class _ToldyaActionSheetContent extends StatefulWidget {
  final FeedModel model;
  final ToldyaType type;
  final GlobalKey<ScaffoldState> scaffoldKey;
  final BuildContext parentContext;

  const _ToldyaActionSheetContent({
    required this.model,
    required this.type,
    required this.scaffoldKey,
    required this.parentContext,
  });

  @override
  State<_ToldyaActionSheetContent> createState() =>
      _ToldyaActionSheetContentState();
}

class _ToldyaActionSheetContentState extends State<_ToldyaActionSheetContent> {
  bool _isMuteLoading = false;

  Future<void> _handleShare() async {
    final l10n = AppLocalizations.of(context)!;
    final uri = Utility.createLinkToCopy(
      context,
      "toldya/${widget.model.key ?? ''}",
    );
    if (!mounted) return;
    if (Navigator.canPop(context)) Navigator.pop(context);
    final description = widget.model.description?.trim() ?? '';
    SharePlus.instance.share(ShareParams(
      text: description.isEmpty ? uri.toString() : '$description\n$uri',
      subject: l10n.appTitle,
    ));
  }

  Future<void> _handleCopyLink() async {
    final l10n = AppLocalizations.of(context)!;
    final uri = Utility.createLinkToCopy(
      context,
      "toldya/${widget.model.key ?? ''}",
    );
    if (!mounted) return;
    if (Navigator.canPop(context)) Navigator.pop(context);
    copyToClipBoard(
      scaffoldKey: widget.scaffoldKey,
      text: uri.toString(),
      message: l10n.copiedToClipboard,
    );
  }

  void _handleGoToProfile() {
    if (Navigator.canPop(context)) Navigator.pop(context);
    Navigator.pushNamed(context, '/ProfilePage/${widget.model.userId}');
  }

  Future<void> _handleMuteToggle() async {
    final authState = Provider.of<AuthState>(context, listen: false);
    final postId = widget.model.key ?? '';
    if (postId.isEmpty) return;
    final isMuted = authState.isPostMuted(postId);
    setState(() => _isMuteLoading = true);
    try {
      if (isMuted) {
        await authState.removeMutedPostId(postId);
      } else {
        await authState.addMutedPostId(postId);
      }
      if (!mounted || !widget.parentContext.mounted) return;
      if (Navigator.canPop(context)) Navigator.pop(context);
      final l10n = AppLocalizations.of(widget.parentContext)!;
      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
        SnackBar(
            content: Text(
                isMuted ? l10n.notificationsUnmuted : l10n.notificationsMuted)),
      );
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n.errorGeneric),
              backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isMuteLoading = false);
    }
  }

  void _showReportReasonSheet() {
    final l10n = AppLocalizations.of(context)!;
    final feedState = Provider.of<FeedState>(context, listen: false);
    final authState = Provider.of<AuthState>(context, listen: false);
    final userId = authState.userId;
    if (userId.isEmpty) return;

    final reasons = [
      ('spam', l10n.reportReasonSpam),
      ('harassment', l10n.reportReasonHarassment),
      ('misleading', l10n.reportReasonMisleading),
      ('other', l10n.reportReasonOther),
    ];

    showModalBottomSheet(
      backgroundColor: Colors.transparent,
      context: context,
      builder: (reasonContext) {
        return Container(
          decoration: BoxDecoration(
            color: ToldyaBottomSheet._contentSheetBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.ruleStrong,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                ),
                SizedBox(height: 8),
                ...reasons.map((r) {
                  final (code, label) = r;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        feedState.addReportToToldyaWithReason(
                            widget.model, userId, code);
                        if (Navigator.canPop(reasonContext)) {
                          Navigator.pop(reasonContext);
                        }
                        if (Navigator.canPop(context)) Navigator.pop(context);
                        ScaffoldMessenger.of(widget.parentContext).showSnackBar(
                          SnackBar(content: Text(l10n.reportReceived)),
                        );
                      },
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        child: Row(
                          children: [
                            Icon(Icons.flag_outlined,
                                size: 24,
                                color:
                                    ToldyaBottomSheet._contentDestructiveColor),
                            SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: AppColor.textPrimaryDark,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleBlockUnblock() {
    final authState = Provider.of<AuthState>(context, listen: false);
    final targetUserId = widget.model.userId ?? '';
    if (targetUserId.isEmpty) return;
    final isInBlackList =
        authState.userModel?.blackList?.contains(targetUserId) ?? false;
    try {
      authState.addBlackList(targetUserId);
      if (Navigator.canPop(context)) Navigator.pop(context);
      final l10n = AppLocalizations.of(widget.parentContext)!;
      ScaffoldMessenger.of(widget.parentContext).showSnackBar(
        SnackBar(
            content:
                Text(isInBlackList ? l10n.userUnblocked : l10n.userBlocked)),
      );
    } catch (_) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(l10n.errorGeneric),
            backgroundColor: AppColors.danger),
      );
    }
  }

  void _handleDelete() {
    final state = Provider.of<FeedState>(context, listen: false);
    if (Navigator.canPop(context)) Navigator.pop(context);
    state
        .deleteToldya(widget.model.key ?? '', widget.type,
            parentkey: widget.model.parentkey)
        .then((_) {
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.of(widget.parentContext)!
                  .predictionDeleted)),
        );
      }
      if (widget.type == ToldyaType.Detail && widget.parentContext.mounted) {
        Navigator.of(widget.parentContext).pop();
        state.removeLastToldyaDetail(widget.model.key ?? '');
      }
    }).catchError((_) {
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext).showSnackBar(
          SnackBar(
            content: Text(
                AppLocalizations.of(widget.parentContext)!.errorDeleteFailed),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    });
  }

  Widget _buildRow({
    required IconData icon,
    required String label,
    required bool isDestructive,
    required VoidCallback? onTap,
    bool isBusy = false,
  }) {
    final color = isDestructive
        ? ToldyaBottomSheet._contentDestructiveColor
        : AppColor.textPrimaryDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isBusy ? null : onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(icon, size: 24, color: color),
              SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight:
                        isDestructive ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ),
              if (isBusy)
                SizedBox(
                  width: 20,
                  height: 20,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: color),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = Provider.of<AuthState>(context, listen: true);
    final isMyPost = authState.userId == widget.model.userId;
    final l10n = AppLocalizations.of(context)!;
    final isMuted = authState.isPostMuted(widget.model.key ?? '');
    final isInBlackList =
        authState.userModel?.blackList?.contains(widget.model.userId ?? '') ??
            false;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 12),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.ruleStrong,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
        ),
        SizedBox(height: 8),
        _buildRow(
          icon: Icons.share_outlined,
          label: l10n.share,
          isDestructive: false,
          onTap: _handleShare,
        ),
        _buildRow(
          icon: Icons.link_outlined,
          label: l10n.copyLink,
          isDestructive: false,
          onTap: _handleCopyLink,
        ),
        if (!isMyPost)
          _buildRow(
            icon: Icons.person_outline,
            label: l10n.goToProfile,
            isDestructive: false,
            onTap: _handleGoToProfile,
          ),
        _buildRow(
          icon: isMuted
              ? Icons.notifications_outlined
              : Icons.notifications_off_outlined,
          label: isMuted
              ? l10n.unmuteNotificationsForPost
              : l10n.muteNotificationsForPost,
          isDestructive: false,
          onTap: _handleMuteToggle,
          isBusy: _isMuteLoading,
        ),
        if (isMyPost) ...[
          _buildRow(
            icon: Icons.edit_outlined,
            label: l10n.editPrediction,
            isDestructive: false,
            onTap: () {
              if (Navigator.canPop(context)) Navigator.pop(context);
              Provider.of<FeedState>(context, listen: false).setToldyaToEdit =
                  widget.model;
              Navigator.pushNamed(context, '/CreateFeedPage/toldya');
            },
          ),
          _buildRow(
            icon: Icons.delete_outlined,
            label: l10n.delete,
            isDestructive: true,
            onTap: _handleDelete,
          ),
        ] else ...[
          _buildRow(
            icon: Icons.flag_outlined,
            label: l10n.report,
            isDestructive: true,
            onTap: _showReportReasonSheet,
          ),
          _buildRow(
            icon: Icons.block_outlined,
            label: isInBlackList
                ? l10n.unblockUser(widget.model.user?.displayName ?? '')
                : l10n.blockUser(widget.model.user?.displayName ?? ''),
            isDestructive: true,
            onTap: _handleBlockUnblock,
          ),
        ],
        SizedBox(height: 20),
      ],
    );
  }
}

enum _StakeSide { yes, no }

/// Hızlı puan ekranı: taraf rengine boyanan sayfa, puan halkası, hızlı
/// seçimler, kazanç önizlemesi ve basılı tutarak gönderme.
class StakeSheet extends StatefulWidget {
  final FeedModel model;
  final int commentFlag;

  /// Yalnızca ekran görüntüsü/test için: verilirse sağlayıcılar okunmaz,
  /// bakiye bu değer kabul edilir ve gönderme devre dışıdır.
  @visibleForTesting
  final int? previewBalance;

  const StakeSheet({
    super.key,
    required this.model,
    this.commentFlag = 0,
    this.previewBalance,
  });

  @override
  State<StakeSheet> createState() => _StakeSheetState();
}

class _StakeSheetState extends State<StakeSheet> {
  late TextEditingController _amountController;
  late _StakeSide _side;
  bool _isPlacingStake = false;
  bool _showSuccess = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _side = widget.commentFlag == AppIcon.hayirCommentFlag
        ? _StakeSide.no
        : _StakeSide.yes;
    final balance = widget.previewBalance ??
        Provider.of<AuthState>(context, listen: false).userModel?.pegCount ??
        0;
    final initial = math.min(25, _maxVal(balance));
    _amountController = TextEditingController(text: '$initial');
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  int _commentFlagForSide(_StakeSide s) =>
      s == _StakeSide.yes ? AppIcon.evetCommentFlag : AppIcon.hayirCommentFlag;

  int _maxVal(int balance) {
    if (balance <= 0) return 0;
    // TEMP: Aggressive max stake cap = 75% of spendable balance.
    // (Rank/pool limits are intentionally disabled for now; can be re-enabled later.)
    return (balance * 0.75).floor();
  }

  int _parseAmount() {
    final t = _amountController.text.trim();
    if (t.isEmpty) return 0;
    return int.tryParse(t) ?? 0;
  }

  void _setAmountClamped(int v, int maxVal) {
    final c = v.clamp(0, maxVal);
    _amountController.text = '$c';
    _amountController.selection =
        TextSelection.collapsed(offset: _amountController.text.length);
  }

  /// Rough pari-mutuel estimate if selected side wins (after fee).
  double? _estimateReturn(int stake, _StakeSide side, FeedModel m) {
    if (stake <= 0) return null;
    final totalYes = sumOfVote(m.likeList ?? []);
    final totalNo = sumOfVote(m.unlikeList ?? []);
    if (totalYes + totalNo <= 0) return null;
    final fee = AppIcon.commissionRate;
    if (side == _StakeSide.yes) {
      final newYes = totalYes + stake;
      if (newYes <= 0) return null;
      return stake + (stake / newYes) * totalNo * (1 - fee);
    } else {
      final newNo = totalNo + stake;
      if (newNo <= 0) return null;
      return stake + (stake / newNo) * totalYes * (1 - fee);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.previewBalance;
    if (preview != null) {
      return _buildSheet(context,
          balance: preview,
          userId: '',
          stakeInFlight: false,
          onSend: () async {});
    }
    return Selector<AuthState, int>(
      selector: (_, a) => a.userModel?.pegCount ?? 0,
      builder: (context, balance, __) {
        final l10n = AppLocalizations.of(context)!;
        final authState = Provider.of<AuthState>(context, listen: false);
        final state = Provider.of<FeedState>(context, listen: false);
        final stakeInFlight = context.select<FeedState, bool>(
          (s) => s.isStakeInFlight(widget.model.key),
        );
        final userId = authState.userId;
        final maxVal = _maxVal(balance);

        Future<void> send() async {
          final amount = _parseAmount();
          if (amount <= 0) {
            setState(() => _inlineError = l10n.pleaseSelectStakeAmount);
            return;
          }
          if (amount > maxVal) {
            setState(() => _inlineError = l10n.maxStakeTokens('$maxVal'));
            return;
          }
          final flag = _commentFlagForSide(_side);
          if (userAlreadyStakedOtherSide(widget.model, userId, flag)) {
            setState(() => _inlineError = l10n.stakeOneSideOnly);
            return;
          }
          if (!mounted) return;
          setState(() {
            _isPlacingStake = true;
            _inlineError = null;
          });
          try {
            await state.submitStake(
              authState,
              widget.model,
              authState.userId,
              amount,
              flag,
              context: context,
            );
            // Tahmin sahibine bildirim sunucuda gönderiliyor (functions: onStakeCreated).
            if (context.mounted) {
              setState(() => _showSuccess = true);
              Future.delayed(const Duration(milliseconds: 450), () {
                if (!context.mounted) return;
                if (Navigator.canPop(context)) Navigator.pop(context);
              });
            }
          } on PlatformException catch (e) {
            if (mounted) {
              setState(() {
                _isPlacingStake = false;
                _inlineError = l10n.gmsError(e.message ?? e.code);
              });
            }
          } on FirebaseFunctionsException catch (e) {
            if (context.mounted) {
              String errorMessage = l10n.stakeErrorGeneric;
              if (e.code.toLowerCase() == 'internal') {
                errorMessage = l10n.gmsUpdateMessage;
              } else if (e.message != null && e.message!.isNotEmpty) {
                errorMessage = e.message!;
              } else if (e.code.isNotEmpty) {
                errorMessage = l10n.errorWithMessage(e.code);
              }
              setState(() {
                _isPlacingStake = false;
                _inlineError = errorMessage;
              });
            }
          } catch (e) {
            if (context.mounted) {
              final msg = e.toString().length > 120
                  ? '${e.toString().substring(0, 120)}...'
                  : e.toString();
              setState(() {
                _isPlacingStake = false;
                _inlineError = l10n.errorWithMessage(msg);
              });
            }
          }
        }

        return _buildSheet(context,
            balance: balance,
            userId: userId,
            stakeInFlight: stakeInFlight,
            onSend: send);
      },
    );
  }

  Widget _buildSheet(
    BuildContext context, {
    required int balance,
    required String userId,
    required bool stakeInFlight,
    required Future<void> Function() onSend,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final maxVal = _maxVal(balance);
    final canYes = !userAlreadyStakedOtherSide(
        widget.model, userId, AppIcon.evetCommentFlag);
    final canNo = !userAlreadyStakedOtherSide(
        widget.model, userId, AppIcon.hayirCommentFlag);

    if (!canYes && _side == _StakeSide.yes && canNo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _side = _StakeSide.no);
      });
    } else if (!canNo && _side == _StakeSide.no && canYes) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _side = _StakeSide.yes);
      });
    }

    final isYes = _side == _StakeSide.yes;
    final sideFill = isYes ? AppColors.yes : AppColors.no;
    final sideText = isYes ? AppColors.yesText : AppColors.noText;
    final deep = isYes ? AppColors.yesDeep : AppColors.noDeep;
    final stake = _parseAmount();
    final est = _estimateReturn(stake, _side, widget.model);
    final gain = est == null ? 0 : (est - stake).round();
    final busy = _isPlacingStake || stakeInFlight;
    final fraction = maxVal <= 0 ? 0.0 : (stake / maxVal).clamp(0.0, 1.0);
    final presets = [25, 50, 100].where((a) => a <= maxVal).toList();

    void selectSide(_StakeSide s) {
      setState(() {
        _side = s;
        _inlineError = null;
        _setAmountClamped(_parseAmount(), maxVal);
      });
    }

    Widget amountChip(String label, int value) {
      final selected = stake == value && value > 0;
      return Material(
        color: selected ? AppColors.ink : Colors.white.withValues(alpha: 0.08),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: busy || maxVal <= 0
              ? null
              : () => setState(() {
                    HapticFeedback.selectionClick();
                    _setAmountClamped(value, maxVal);
                    _inlineError = null;
                  }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Text(
              label,
              style: AppType.body(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? deep : AppColors.ink,
              ),
            ),
          ),
        ),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: deep,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
          20, 10, 20, MediaQuery.of(context).padding.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                isYes ? l10n.stakeYouSaidYes : l10n.stakeYouSaidNo,
                style: AppType.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: sideText,
                  letterSpacing: 1.6,
                ),
              ),
              const Spacer(),
              _SidePill(
                label: l10n.stakeSheetSideYes,
                selected: isYes,
                enabled: canYes && !busy,
                fill: AppColors.yes,
                onTap: () => selectSide(_StakeSide.yes),
              ),
              const SizedBox(width: 6),
              _SidePill(
                label: l10n.stakeSheetSideNo,
                selected: !isYes,
                enabled: canNo && !busy,
                fill: AppColors.no,
                onTap: () => selectSide(_StakeSide.no),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.model.description ?? l10n.prediction,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppType.headline(
                fontSize: 20, fontWeight: FontWeight.w600, height: 1.25),
          ),
          const SizedBox(height: 18),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    width: 210,
                    height: 210,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: fraction),
                            duration: const Duration(milliseconds: 220),
                            builder: (context, v, _) => CustomPaint(
                              painter: _StakeRingPainter(
                                fraction: v,
                                color: sideFill,
                                track: Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 150,
                              child: TextField(
                                controller: _amountController,
                                enabled: !busy && maxVal > 0,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
                                textAlign: TextAlign.center,
                                style: AppType.headline(
                                    fontSize: 54,
                                    fontWeight: FontWeight.w700,
                                    height: 1.0),
                                decoration: const InputDecoration(
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  hintText: '0',
                                ),
                                onChanged: (s) {
                                  final v = int.tryParse(s) ?? 0;
                                  if (v > maxVal) {
                                    _setAmountClamped(maxVal, maxVal);
                                  }
                                  setState(() => _inlineError = null);
                                },
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.stakeRingOf(formatThousands(balance)),
                              style: AppType.body(
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: 0.65)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (maxVal <= 0)
                    Text(
                      l10n.tokenInsufficient,
                      style:
                          AppType.body(fontSize: 13, color: AppColors.danger),
                      textAlign: TextAlign.center,
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final p in presets) amountChip('$p', p),
                        amountChip(l10n.stakeMaxChip, maxVal),
                      ],
                    ),
                  const SizedBox(height: 18),
                  if (gain > 0)
                    Text(
                      l10n.stakeWinPreview(formatThousands(gain)),
                      textAlign: TextAlign.center,
                      style: AppType.headline(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.maxStakeTokens(formatThousands(maxVal))} · ${l10n.potentialReturnDisclaimer}',
                    textAlign: TextAlign.center,
                    style: AppType.body(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.55)),
                  ),
                  if (_inlineError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _inlineError!,
                      textAlign: TextAlign.center,
                      style: AppType.body(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.danger),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _HoldToSend(
            label: l10n.stakeHoldToSend,
            color: sideFill,
            busy: busy,
            done: _showSuccess,
            enabled: maxVal > 0 && stake > 0,
            onConfirmed: onSend,
          ),
        ],
      ),
    );
  }
}

class _SidePill extends StatelessWidget {
  const _SidePill({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.fill,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final Color fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled || selected ? 1 : 0.4,
      child: Material(
        color: selected ? fill : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
              color: selected ? fill : Colors.white.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled && !selected ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(
              label,
              style: AppType.body(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StakeRingPainter extends CustomPainter {
  _StakeRingPainter({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (fraction <= 0) return;
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(covariant _StakeRingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// Basılı tutunca dolan gönder düğmesi; dolunca [onConfirmed] çağrılır.
class _HoldToSend extends StatefulWidget {
  const _HoldToSend({
    required this.label,
    required this.color,
    required this.busy,
    required this.done,
    required this.enabled,
    required this.onConfirmed,
  });

  final String label;
  final Color color;
  final bool busy;
  final bool done;
  final bool enabled;
  final Future<void> Function() onConfirmed;

  @override
  State<_HoldToSend> createState() => _HoldToSendState();
}

class _HoldToSendState extends State<_HoldToSend>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          HapticFeedback.mediumImpact();
          widget.onConfirmed().whenComplete(() {
            if (mounted && !widget.done) _c.value = 0;
          });
        }
      });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _active => widget.enabled && !widget.busy && !widget.done;

  void _release() {
    if (_c.status != AnimationStatus.completed) _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: _active ? (_) => _c.forward() : null,
        onTapUp: _active ? (_) => _release() : null,
        onTapCancel: _active ? _release : null,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final fill = widget.done ? 1.0 : _c.value;
            return Container(
              height: 58,
              decoration: BoxDecoration(
                color: _active || widget.busy || widget.done
                    ? widget.color.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  FractionallySizedBox(
                    widthFactor: fill,
                    heightFactor: 1,
                    child: Container(color: widget.color),
                  ),
                  Center(
                    child: widget.busy && !widget.done
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: Colors.white),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                widget.done
                                    ? Icons.check_rounded
                                    : Icons.touch_app_outlined,
                                size: 20,
                                color: Colors.white.withValues(
                                    alpha: _active || widget.done ? 1 : 0.5),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.label,
                                style: AppType.body(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withValues(
                                      alpha: _active || widget.done ? 1 : 0.5),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
