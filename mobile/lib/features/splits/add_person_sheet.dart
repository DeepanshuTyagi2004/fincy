import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/reveal.dart';
import '../../widgets/search_field.dart';
import '../shell/fincy_snack.dart';
import 'contact_picker.dart';
import 'invite_to_fincy_sheet.dart';
import 'pending_people.dart';
import 'people_repository.dart';
import 'phone_number.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Who the add-people sheet gave back.
sealed class PickedPerson {
  const PickedPerson();
}

/// Someone on Fincy. [invited] is true when an invite or a connection request
/// was just sent (they are not in the split or group until they accept).
class FincyPerson extends PickedPerson {
  const FincyPerson(this.member, {required this.invited});

  final Member member;
  final bool invited;
}

/// Someone not on Fincy, saved on this phone only.
class LocalPerson extends PickedPerson {
  const LocalPerson(this.member);

  final PendingMember member;
}

/// The Fincy account of someone saved on this phone as not on Fincy, or null
/// while they have none (or it cannot be checked now).
Future<Member?> lookupJoined(
  PeopleRepository people,
  PendingMember saved,
) async {
  try {
    final found = await people.lookup(
      normalizeIndianPhone(saved.phone) ?? saved.phone,
    );
    return found is OnFincy ? found.member : null;
  } on Object {
    return null;
  }
}

/// What the sheet does as it opens, for a button that names one way of adding.
enum AddPersonStart { contacts, number }

/// Opens the add-people sheet. With [groupId] a Fincy person gets a group
/// invite; without, a connection request. With [deferInvite] nothing is sent:
/// the Fincy person comes back as [FincyPerson] with `invited` false and the
/// caller invites once the group exists. Null when the user closes the sheet.
Future<PickedPerson?> showAddPersonSheet(
  BuildContext context, {
  String? groupId,
  bool deferInvite = false,
  AddPersonStart? start,
}) => showFincyBottomSheet<PickedPerson>(
  context,
  title: AppLocalizations.of(context).addPersonTitle,
  builder: (_) =>
      AddPersonSheet(groupId: groupId, deferInvite: deferInvite, start: start),
);

class AddPersonSheet extends ConsumerStatefulWidget {
  const AddPersonSheet({
    super.key,
    this.groupId,
    this.deferInvite = false,
    this.start,
  });

  final String? groupId;
  final bool deferInvite;
  final AddPersonStart? start;

  @override
  ConsumerState<AddPersonSheet> createState() => _AddPersonSheetState();
}

class _AddPersonSheetState extends ConsumerState<AddPersonSheet> {
  final _search = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _typing = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _typing = widget.start == AddPersonStart.number;
    if (widget.start == AddPersonStart.contacts) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickContact());
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickContact() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    PickedContact? contact;
    try {
      contact = await ref.read(contactPickerProvider)();
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.addPersonPickFailed;
        });
      }
      return;
    }
    if (!mounted) return;
    if (contact == null) {
      setState(() => _busy = false);
      return;
    }
    if (contact.numbers.isEmpty) {
      setState(() {
        _busy = false;
        _error = l10n.addPersonNoNumber;
      });
      return;
    }
    var number = contact.numbers.first;
    if (contact.numbers.length > 1) {
      final chosen = await showFincyBottomSheet<String>(
        context,
        title: l10n.addPersonNumberChoose,
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final n in contact!.numbers)
              ListRow(
                icon: Icons.phone_outlined,
                title: n,
                titleMaxLines: null,
                onTap: () => Navigator.of(sheet).pop(n),
              ),
          ],
        ),
      );
      if (!mounted) return;
      if (chosen == null) {
        setState(() => _busy = false);
        return;
      }
      number = chosen;
    }
    await _resolve(contact.name, number);
  }

  Future<void> _submitTyped() {
    final l10n = AppLocalizations.of(context);
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = l10n.splitsPersonInvalid);
      return Future.value();
    }
    return _resolve(_name.text.trim(), _phone.text);
  }

  /// Looks the number up and acts on the answer. Only the number the user
  /// picked or typed goes to the server, and only to the lookup.
  Future<void> _resolve(String name, String rawPhone) async {
    final l10n = AppLocalizations.of(context);
    final phone = normalizeIndianPhone(rawPhone);
    if (phone == null) {
      setState(() => _error = l10n.addPersonBadNumber);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final PersonLookup found;
    try {
      found = await ref.read(peopleRepositoryProvider).lookup(phone);
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.addPersonLookupFailed;
        });
      }
      return;
    }
    if (!mounted) return;
    switch (found) {
      case OnFincy(:final member):
        await _addFincy(member);
      case SelfLookup():
        setState(() {
          _busy = false;
          _error = l10n.addPersonYourself;
        });
      case NotOnFincy():
        await _addLocal(name, phone);
    }
  }

  Future<void> _addFincy(Member member) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final people = ref.read(peopleRepositoryProvider);
    final groupId = widget.groupId;
    try {
      if (widget.deferInvite) {
        Navigator.of(context).pop(FincyPerson(member, invited: false));
        return;
      }
      if (groupId != null) {
        await people.inviteToGroup(groupId, member.userId);
      } else if (await people.requestConnection(member.userId) == null) {
        // Already connected: nothing was sent, they can be picked now.
        showFincySnack(messenger, l10n.addPersonConnected(member.name));
        if (mounted) {
          Navigator.of(context).pop(FincyPerson(member, invited: false));
        }
        return;
      }
    } on ReinviteTooSoon {
      _fail(l10n.addPersonDeclined(member.name));
      return;
    } on AlreadyMember {
      _fail(l10n.addPersonAlreadyMember(member.name));
      return;
    } on Object {
      _fail(l10n.splitsErrorMessage);
      return;
    }
    ref.invalidate(invitesProvider);
    ref.invalidate(groupDetailProvider);
    showFincySnack(
      messenger,
      groupId == null
          ? l10n.addPersonRequested(member.name)
          : l10n.addPersonInvited(member.name),
    );
    if (mounted) Navigator.of(context).pop(FincyPerson(member, invited: true));
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  /// Not on Fincy: kept on this phone, then the invite message opens.
  Future<void> _addLocal(String name, String phone) async {
    final notifier = ref.read(pendingPeopleProvider.notifier);
    final existing = (await ref.read(pendingPeopleProvider.future)).members
        .where((m) => (normalizeIndianPhone(m.phone) ?? m.phone) == phone);
    final member = existing.isNotEmpty
        ? existing.first
        : await notifier.add(name, phone);
    if (!mounted) return;
    await showInviteToFincy(
      context,
      name: member.name,
      phone: phone,
      id: member.id,
    );
    if (mounted) Navigator.of(context).pop(LocalPerson(member));
  }

  /// Someone kept on this phone may have joined since: the number is checked
  /// again. Without an answer they are picked as saved.
  Future<void> _pickLocal(PendingMember saved) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final found = await lookupJoined(ref.read(peopleRepositoryProvider), saved);
    if (!mounted) return;
    if (found == null) {
      Navigator.of(context).pop(LocalPerson(saved));
      return;
    }
    await _addFincy(found);
  }

  Future<void> _pickKnown(Member member) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    if (widget.groupId == null || widget.deferInvite) {
      Navigator.of(context).pop(FincyPerson(member, invited: false));
      return;
    }
    await _addFincy(member);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final query = _search.text.trim().toLowerCase();
    final people = ref.watch(peopleProvider).value ?? const <Member>[];
    // Requests (or invites to this group) sent and not answered yet.
    final waiting = [
      for (final i
          in ref.watch(invitesProvider).value?.outgoing ?? const <Invite>[])
        if (i.status == 'pending' &&
            i.groupId == widget.groupId &&
            !people.any((p) => p.userId == i.invitee.userId) &&
            (query.isEmpty || i.invitee.name.toLowerCase().contains(query)))
          i.invitee,
    ];
    final pending = widget.groupId == null
        ? ref.watch(pendingPeopleProvider).value?.members ??
              const <PendingMember>[]
        : const <PendingMember>[];
    final known = [
      for (final m in people)
        if (query.isEmpty || m.name.toLowerCase().contains(query)) m,
    ];
    final local = [
      for (final m in pending)
        if (query.isEmpty || m.name.toLowerCase().contains(query)) m,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FincySearchField(
          controller: _search,
          hint: l10n.addPersonSearch,
          onChanged: (_) => setState(() {}),
        ),
        Reveal(
          child: people.isEmpty && pending.isEmpty && waiting.isEmpty
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s8),
                    if (known.isEmpty && local.isEmpty && waiting.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(Space.s12),
                        child: Text(
                          l10n.addPersonNoPeople,
                          style: text.bodyMedium!.copyWith(color: colors.text3),
                        ),
                      ),
                    for (final m in known)
                      ListRow(
                        leading: PersonOrb(
                          id: m.userId,
                          name: m.name,
                          size: SplitsTokens.rowOrb,
                        ),
                        title: m.name,
                        titleMaxLines: null,
                        subtitle: l10n.splitsOnFincy,
                        trailing: Text(
                          l10n.addPersonAdd,
                          style: text.labelLarge,
                        ),
                        onTap: _busy ? null : () => _pickKnown(m),
                      ),
                    for (final m in waiting)
                      ListRow(
                        leading: PersonOrb(
                          id: m.userId,
                          name: m.name,
                          size: SplitsTokens.rowOrb,
                        ),
                        title: m.name,
                        titleMaxLines: null,
                        subtitle: l10n.addPersonInvitedWaiting,
                      ),
                    for (final m in local)
                      ListRow(
                        leading: PersonOrb(
                          id: m.id,
                          name: m.name,
                          size: SplitsTokens.rowOrb,
                        ),
                        title: m.name,
                        titleMaxLines: null,
                        subtitle: l10n.splitsNotOnFincy,
                        trailing: Text(
                          l10n.addPersonAdd,
                          style: text.labelLarge,
                        ),
                        onTap: _busy ? null : () => _pickLocal(m),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: Space.s8),
        Divider(height: 1, color: colors.line),
        const SizedBox(height: Space.s8),
        ListRow(
          key: const ValueKey('add-person-contacts'),
          icon: Icons.contacts_outlined,
          title: l10n.addPersonContacts,
          titleMaxLines: null,
          chevron: true,
          onTap: _busy ? null : _pickContact,
        ),
        ListRow(
          key: const ValueKey('add-person-number'),
          icon: Icons.dialpad_rounded,
          title: l10n.addPersonType,
          titleMaxLines: null,
          chevron: true,
          onTap: _busy ? null : () => setState(() => _typing = !_typing),
        ),
        Reveal(
          child: !_typing
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l10n.splitsNameLabel,
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: l10n.splitsPhoneLabel,
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    FincyButton(
                      kind: FincyButtonKind.outline,
                      label: l10n.addPersonCheck,
                      onPressed: _busy ? null : _submitTyped,
                    ),
                  ],
                ),
        ),
        Reveal(
          child: _error == null
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Space.s12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: text.bodyMedium!.copyWith(color: colors.error),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: Space.s12),
        Text(
          l10n.addPersonNote,
          style: text.bodySmall!.copyWith(color: colors.text3),
        ),
      ],
    );
  }
}
