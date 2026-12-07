import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../data/remote/group_models.dart';
import '../welcome/welcome_screen.dart';
import 'friends_controller.dart';
import 'group_controller.dart';
import 'leaderboard_controller.dart';
import '../map/map_legend.dart' show meetupColor;
import '../map/meetup_sheet.dart' show SeenButton, SeenChecklist;
import 'leaderboard_view.dart';
import 'meetups_controller.dart';
import 'piste_competitions_view.dart';

/// Opens WhatsApp with the text; false when that did not work.
typedef ShareHandler = Future<bool> Function(String text);

Future<bool> shareViaWhatsApp(String text) async {
  try {
    return await launchUrl(
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}

/// Group tab (design screen 5): create or join; then code, QR, leaderboard,
/// and location sharing.
class GroupScreen extends StatefulWidget {
  const GroupScreen({
    super.key,
    required this.controller,
    required this.areaId,
    required this.areaName,
    this.onShare = shareViaWhatsApp,
    this.leaderboard,
    this.friends,
    this.onRefresh,
    this.meetups,
    this.onShowMeetup,
    this.onOpenReport,
    this.pisteMap,
  });

  /// Small map of a piste in the leaderboard's Pistes tab.
  final PisteMapBuilder? pisteMap;

  final MeetupsController? meetups;

  /// Switches to the map (to see or plan a meetup).
  final VoidCallback? onShowMeetup;

  /// Opens the vacation report (or the interim standings) of a group.
  final void Function(Group group)? onOpenReport;

  final GroupController controller;

  /// Area a new group is made for: the one on the map. Null when none is downloaded.
  final String? areaId;
  final String? Function(String areaId) areaName;
  final ShareHandler onShare;
  final LeaderboardController? leaderboard;
  final FriendsController? friends;

  /// Pull to refresh: send the queue and fetch everything again.
  final Future<void> Function()? onRefresh;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  GroupController get controller => widget.controller;
  String? _shownGroup;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onGroup);
    _onGroup();
  }

  @override
  void dispose() {
    controller.removeListener(_onGroup);
    super.dispose();
  }

  /// Fetch the leaderboard when the tab opens or the group changes.
  void _onGroup() {
    final id = controller.group?.id;
    if (id == _shownGroup) return;
    _shownGroup = id;
    if (id != null) unawaited(widget.leaderboard?.refresh());
  }

  Future<void> _refresh() async {
    await controller.sync();
    await widget.onRefresh?.call();
    await widget.leaderboard?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final group = controller.group;
        return SafeArea(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: group == null ? _noGroup(context) : _withGroup(context, group),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _noGroup(BuildContext context) {
    return [
      _Title('Groep'),
      const SizedBox(height: 6),
      const Text('Maak een groep en deel de code, of word lid met de code van een vriend.',
          style: TextStyle(fontSize: 15, height: 1.4, color: AppColors.textSoft)),
      if (!controller.hasBackend) ...[
        const SizedBox(height: 16),
        _Notice(GroupException.notConfigured.message),
      ],
      if (controller.error != null) ...[
        const SizedBox(height: 16),
        _Notice(controller.error!, isError: true),
      ],
      const SizedBox(height: 20),
      _JoinCard(controller: controller),
      const SizedBox(height: 16),
      _CreateCard(
          controller: controller,
          areaId: widget.areaId,
          areaName: widget.areaId == null ? null : widget.areaName(widget.areaId!)),
      const SizedBox(height: 24),
      _ProfileButton(controller: controller),
    ];
  }

  List<Widget> _withGroup(BuildContext context, Group group) {
    final area = widget.areaName(group.areaId) ?? group.areaId;
    final count = controller.members.length;
    final board = widget.leaderboard;
    return [
      _Title(group.name),
      const SizedBox(height: 4),
      Text(count == 0 ? area : '$count ${count == 1 ? 'lid' : 'leden'} · $area',
          style: const TextStyle(fontSize: 14, color: AppColors.textSoft)),
      if (controller.error != null) ...[
        const SizedBox(height: 16),
        _Notice(controller.error!, isError: true),
      ],
      if (group.isClosed) ...[
        const SizedBox(height: 16),
        _ClosedCard(
          group: group,
          onReport: widget.onOpenReport == null ? null : () => widget.onOpenReport!(group),
          onNew: controller.startNew,
        ),
      ] else if (widget.onOpenReport != null) ...[
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => widget.onOpenReport!(group),
            icon: const Icon(Icons.emoji_events_outlined),
            label: const Text('Tussenstand en prijzen'),
          ),
        ),
      ],
      if (widget.meetups != null && !group.isClosed) ...[
        const SizedBox(height: 16),
        _MeetupsCard(controller: widget.meetups!, onShowMap: widget.onShowMeetup),
      ],
      const SizedBox(height: 20),
      if (board != null) ...[
        LeaderboardView(board: board, myId: controller.userId, friends: widget.friends, pisteMap: widget.pisteMap),
      ] else ...[
        const Text('Leden', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSoft)),
        const SizedBox(height: 4),
        if (controller.members.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('De ledenlijst verschijnt als je weer bereik hebt.',
                style: TextStyle(fontSize: 14, color: AppColors.textQuiet)),
          ),
        for (final m in controller.members) _MemberRow(member: m, isMe: m.userId == controller.userId),
      ],
      if (!group.isClosed) ...[
        const SizedBox(height: 16),
        _SharingSwitch(controller: controller),
        // The code is needed once, to invite: at the bottom.
        const SizedBox(height: 20),
        _CodeCard(group: group, onShare: () => _share(context, group)),
      ],
      if (controller.isOwner && !group.isClosed) ...[
        const SizedBox(height: 20),
        OutlinedButton.icon(
          key: const Key('close-vacation'),
          onPressed: controller.busy ? null : () => _confirmClose(context, group),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Vakantie afsluiten'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(AppTheme.largeTapTarget),
            foregroundColor: const Color(0xFFF5B301),
            side: const BorderSide(color: Color(0xFFF5B301)),
          ),
        ),
      ],
      const SizedBox(height: 24),
      _ProfileButton(controller: controller),
      const SizedBox(height: 8),
      SizedBox(
        height: AppTheme.largeTapTarget,
        child: TextButton(
          onPressed: controller.busy ? null : () => _confirmLeave(context, group),
          style: TextButton.styleFrom(foregroundColor: AppColors.textQuiet),
          child: const Text('Groep verlaten'),
        ),
      ),
    ];
  }

  Future<void> _share(BuildContext context, Group group) async {
    final text = inviteText(group, inviteUrl: controller.inviteUrl);
    if (await widget.onShare(text)) return;
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp niet gevonden. De uitnodiging staat op je klembord.')),
      );
    }
  }

  Future<void> _confirmClose(BuildContext context, Group group) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('"${group.name}" afsluiten?'),
        content: const Text(
            'Iedereen krijgt het vakantierapport met het leaderboard en de prijzen. Live volgen stopt en er kan '
            'niemand meer bij. Dit kun je niet terugdraaien.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuleren')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Afsluiten')),
        ],
      ),
    );
    if (ok != true) return;
    if (await controller.closeGroup() && context.mounted) {
      widget.onOpenReport?.call(controller.group ?? group);
    }
  }

  Future<void> _confirmLeave(BuildContext context, Group group) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('"${group.name}" verlaten?'),
        content: const Text('Je vrienden zien je dan niet meer. Met de code kun je later weer lid worden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuleren')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Verlaten')),
        ],
      ),
    );
    if (ok == true) await controller.leave();
  }
}

/// Upcoming meetups of the group, and how to plan one.
class _MeetupsCard extends StatelessWidget {
  const _MeetupsCard({required this.controller, this.onShowMap});

  final MeetupsController controller;
  final VoidCallback? onShowMap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final list = controller.meetups;
        final now = DateTime.now();
        return _Card(
            children: [
              const Row(
                children: [
                  Icon(Icons.location_on, size: 20, color: meetupColor),
                  SizedBox(width: 8),
                  Text('Afspreken', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text)),
                ],
              ),
              const SizedBox(height: 6),
              if (list.isEmpty)
                const Text('Nog geen afspraak. Zet op de kaart een pin met de pin-knop rechtsboven.',
                    style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
              for (final m in list)
                // Own Material: the card's background would hide the ink.
                Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.place, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text([meetupWhen(m.meetAt, now), ?m.note].join(' · '),
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 6),
                        SeenChecklist(seen: controller.seenList(m)),
                        if (controller.unseen.any((u) => u.id == m.id)) ...[
                          const SizedBox(height: 8),
                          SeenButton(onPressed: () => controller.markSeen(m.id)),
                        ],
                      ],
                    ),
                    trailing: IconButton(
                      tooltip: 'Afspraak weghalen',
                      icon: const Icon(Icons.close),
                      onPressed: () => controller.remove(m.id),
                    ),
                    onTap: onShowMap,
                  ),
                ),
              if (onShowMap != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onShowMap,
                    icon: const Icon(Icons.map_outlined),
                    label: Text(list.isEmpty ? 'Naar de kaart' : 'Bekijk op de kaart'),
                  ),
                ),
            ],
        );
      },
    );
  }
}

/// "Locatie delen: aan / gepauzeerd" with a switch, as in the design.
class _SharingSwitch extends StatelessWidget {
  const _SharingSwitch({required this.controller});

  final GroupController controller;

  @override
  Widget build(BuildContext context) {
    final on = controller.sharing;
    return Semantics(
      toggled: on,
      button: true,
      label: 'Locatie delen',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => controller.setSharing(!on),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(on ? 'Locatie delen: aan' : 'Locatie delen: gepauzeerd',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 44,
                height: 26,
                padding: const EdgeInsets.all(3),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: on ? const Color(0xFF22C55E) : const Color(0xFF2B4A6B),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 28));
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isError ? AppColors.recording : AppColors.border),
      ),
      child: Row(
        children: [
          Icon(isError ? Icons.error_outline : Icons.info_outline,
              color: isError ? AppColors.recording : AppColors.accent),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: AppColors.text))),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _JoinCard extends StatefulWidget {
  const _JoinCard({required this.controller});

  final GroupController controller;

  @override
  State<_JoinCard> createState() => _JoinCardState();
}

class _JoinCardState extends State<_JoinCard> {
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final ready = GroupCode.isValid(_code.text) && !c.busy && c.hasBackend;
    return _Card(children: [
      const Text('Lid worden', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
      const SizedBox(height: 12),
      TextField(
        key: const Key('join-code'),
        controller: _code,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.go,
        onSubmitted: (_) => ready ? c.join(_code.text) : null,
        style: const TextStyle(
            fontFamily: AppTheme.displayFont, fontSize: 22, letterSpacing: 3, color: AppColors.text),
        decoration: inputDecoration(hint: 'K7Q 4ZM'),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: AppTheme.largeTapTarget,
        child: FilledButton(
          onPressed: ready ? () => c.join(_code.text) : null,
          child: Text(c.busy ? 'Even geduld…' : 'Lid worden'),
        ),
      ),
    ]);
  }
}

class _CreateCard extends StatefulWidget {
  const _CreateCard({required this.controller, required this.areaId, required this.areaName});

  final GroupController controller;
  final String? areaId;
  final String? areaName;

  @override
  State<_CreateCard> createState() => _CreateCardState();
}

class _CreateCardState extends State<_CreateCard> {
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() {
    widget.controller.create(name: _name.text, areaId: widget.areaId!);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final areaId = widget.areaId;
    final ready = areaId != null && _name.text.trim().isNotEmpty && !c.busy && c.hasBackend;
    return _Card(children: [
      const Text('Nieuwe groep', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
      const SizedBox(height: 4),
      Text(
        areaId == null
            ? 'Download eerst een skigebied. De groep hoort bij dat gebied.'
            : 'Voor ${widget.areaName ?? areaId}',
        style: const TextStyle(fontSize: 14, color: AppColors.textQuiet),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('group-name'),
        controller: _name,
        enabled: areaId != null,
        maxLength: Group.maxNameLength,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => ready ? _create() : null,
        style: const TextStyle(fontSize: 18, color: AppColors.text),
        decoration: inputDecoration(hint: 'Bijvoorbeeld Flachau 2027'),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: AppTheme.largeTapTarget,
        child: OutlinedButton(
          onPressed: ready ? _create : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.accent,
            side: const BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontFamily: AppTheme.displayFont, fontWeight: FontWeight.w600, fontSize: 17),
          ),
          child: const Text('Groep maken'),
        ),
      ),
    ]);
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.group, required this.onShare});

  final Group group;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final code = GroupCode.format(group.code);
    return _Card(children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Groepscode', style: TextStyle(fontSize: 13, color: AppColors.textQuiet)),
                const SizedBox(height: 2),
                SelectableText(code,
                    style: const TextStyle(
                        fontFamily: AppTheme.displayFont,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                        color: AppColors.text)),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'QR-code groot tonen',
            child: InkWell(
              onTap: () => _showQr(context),
              borderRadius: BorderRadius.circular(8),
              child: _Qr(data: group.code, size: 64),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 52,
        child: FilledButton.icon(
          onPressed: onShare,
          icon: const Icon(Icons.share, size: 20),
          label: const Text('Deel via WhatsApp'),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: AppTheme.minTapTarget,
        child: TextButton.icon(
          onPressed: () {
            unawaited(Clipboard.setData(ClipboardData(text: group.code)));
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Code $code gekopieerd')));
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Code kopiëren'),
        ),
      ),
    ]);
  }

  void _showQr(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppColors.surface,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Qr(data: group.code, size: 240),
              const SizedBox(height: 16),
              Text(GroupCode.format(group.code),
                  style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                      color: AppColors.text)),
              const SizedBox(height: 4),
              Text(group.name, style: const TextStyle(color: AppColors.textSoft)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dark modules on a snow-white tile so phone cameras read it easily.
class _Qr extends StatelessWidget {
  const _Qr({required this.data, required this.size});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.text, borderRadius: BorderRadius.circular(8)),
      padding: EdgeInsets.all(size / 16),
      child: QrImageView(
        data: data,
        size: size - size / 8,
        padding: EdgeInsets.zero,
        backgroundColor: AppColors.text,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.background),
        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.background),
        semanticsLabel: 'QR-code om lid te worden',
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.isMe});

  final GroupMember member;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.surface2))),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: colorFromHex(member.color), shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(isMe ? '${member.name} (jij)' : member.name,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
          ),
          if (!member.sharing)
            const Text('Delen gepauzeerd', style: TextStyle(fontSize: 13, color: AppColors.textQuiet)),
        ],
      ),
    );
  }
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.controller});

  final GroupController controller;

  @override
  Widget build(BuildContext context) {
    final p = controller.profile;
    return SizedBox(
      height: AppTheme.largeTapTarget,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (context) => WelcomeScreen(
            initial: p,
            onSave: (profile) async {
              await controller.saveProfile(profile);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        )),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        // In a group: the color the others see you in (given by the group).
        icon: controller.group == null || p == null
            ? const Icon(Icons.person_outline, size: 18)
            : Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: colorFromHex(p.color), shape: BoxShape.circle),
              ),
        label: Text(p == null ? 'Naam' : '${p.name} · naam wijzigen'),
      ),
    );
  }
}

/// A closed vacation: the report, and a way to start a new group.
class _ClosedCard extends StatelessWidget {
  const _ClosedCard({required this.group, required this.onReport, required this.onNew});

  final Group group;
  final VoidCallback? onReport;
  final Future<void> Function() onNew;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF5B301), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(children: [
            Icon(Icons.emoji_events, color: Color(0xFFF5B301), size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text('Vakantie afgesloten',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text)),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('Het rapport met het leaderboard en de prijzen staat ook altijd onder Geschiedenis.',
              style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
          const SizedBox(height: 12),
          if (onReport != null)
            FilledButton.icon(
              key: const Key('open-report'),
              onPressed: onReport,
              icon: const Icon(Icons.emoji_events),
              label: const Text('Bekijk het vakantierapport'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          const SizedBox(height: 8),
          TextButton(onPressed: onNew, child: const Text('Nieuwe groep maken of lid worden')),
        ],
      ),
    );
  }
}
