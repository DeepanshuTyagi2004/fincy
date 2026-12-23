// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $SourceEventsTable extends SourceEvents
    with TableInfo<$SourceEventsTable, SourceEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SourceEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _senderMeta = const VerificationMeta('sender');
  @override
  late final GeneratedColumn<String> sender = GeneratedColumn<String>(
    'sender',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inboxIdMeta = const VerificationMeta(
    'inboxId',
  );
  @override
  late final GeneratedColumn<int> inboxId = GeneratedColumn<int>(
    'inbox_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fingerprintMeta = const VerificationMeta(
    'fingerprint',
  );
  @override
  late final GeneratedColumn<String> fingerprint = GeneratedColumn<String>(
    'fingerprint',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _receivedAtMeta = const VerificationMeta(
    'receivedAt',
  );
  @override
  late final GeneratedColumn<DateTime> receivedAt = GeneratedColumn<DateTime>(
    'received_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outcomeMeta = const VerificationMeta(
    'outcome',
  );
  @override
  late final GeneratedColumn<String> outcome = GeneratedColumn<String>(
    'outcome',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bundleVersionMeta = const VerificationMeta(
    'bundleVersion',
  );
  @override
  late final GeneratedColumn<int> bundleVersion = GeneratedColumn<int>(
    'bundle_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _templateRevMeta = const VerificationMeta(
    'templateRev',
  );
  @override
  late final GeneratedColumn<int> templateRev = GeneratedColumn<int>(
    'template_rev',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _amountPaiseMeta = const VerificationMeta(
    'amountPaise',
  );
  @override
  late final GeneratedColumn<int> amountPaise = GeneratedColumn<int>(
    'amount_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bankMeta = const VerificationMeta('bank');
  @override
  late final GeneratedColumn<String> bank = GeneratedColumn<String>(
    'bank',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accountLast4Meta = const VerificationMeta(
    'accountLast4',
  );
  @override
  late final GeneratedColumn<String> accountLast4 = GeneratedColumn<String>(
    'account_last4',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _counterpartyMeta = const VerificationMeta(
    'counterparty',
  );
  @override
  late final GeneratedColumn<String> counterparty = GeneratedColumn<String>(
    'counterparty',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _upiIdMeta = const VerificationMeta('upiId');
  @override
  late final GeneratedColumn<String> upiId = GeneratedColumn<String>(
    'upi_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _referenceMeta = const VerificationMeta(
    'reference',
  );
  @override
  late final GeneratedColumn<String> reference = GeneratedColumn<String>(
    'reference',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
    'method',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('sms'),
  );
  static const VerificationMeta _externalIdMeta = const VerificationMeta(
    'externalId',
  );
  @override
  late final GeneratedColumn<String> externalId = GeneratedColumn<String>(
    'external_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _balancePaiseMeta = const VerificationMeta(
    'balancePaise',
  );
  @override
  late final GeneratedColumn<int> balancePaise = GeneratedColumn<int>(
    'balance_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sender,
    inboxId,
    fingerprint,
    receivedAt,
    outcome,
    reason,
    bundleVersion,
    templateId,
    templateRev,
    amountPaise,
    direction,
    occurredAt,
    bank,
    accountLast4,
    counterparty,
    upiId,
    reference,
    method,
    channel,
    externalId,
    balancePaise,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'source_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<SourceEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('sender')) {
      context.handle(
        _senderMeta,
        sender.isAcceptableOrUnknown(data['sender']!, _senderMeta),
      );
    } else if (isInserting) {
      context.missing(_senderMeta);
    }
    if (data.containsKey('inbox_id')) {
      context.handle(
        _inboxIdMeta,
        inboxId.isAcceptableOrUnknown(data['inbox_id']!, _inboxIdMeta),
      );
    }
    if (data.containsKey('fingerprint')) {
      context.handle(
        _fingerprintMeta,
        fingerprint.isAcceptableOrUnknown(
          data['fingerprint']!,
          _fingerprintMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fingerprintMeta);
    }
    if (data.containsKey('received_at')) {
      context.handle(
        _receivedAtMeta,
        receivedAt.isAcceptableOrUnknown(data['received_at']!, _receivedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_receivedAtMeta);
    }
    if (data.containsKey('outcome')) {
      context.handle(
        _outcomeMeta,
        outcome.isAcceptableOrUnknown(data['outcome']!, _outcomeMeta),
      );
    } else if (isInserting) {
      context.missing(_outcomeMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    }
    if (data.containsKey('bundle_version')) {
      context.handle(
        _bundleVersionMeta,
        bundleVersion.isAcceptableOrUnknown(
          data['bundle_version']!,
          _bundleVersionMeta,
        ),
      );
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    }
    if (data.containsKey('template_rev')) {
      context.handle(
        _templateRevMeta,
        templateRev.isAcceptableOrUnknown(
          data['template_rev']!,
          _templateRevMeta,
        ),
      );
    }
    if (data.containsKey('amount_paise')) {
      context.handle(
        _amountPaiseMeta,
        amountPaise.isAcceptableOrUnknown(
          data['amount_paise']!,
          _amountPaiseMeta,
        ),
      );
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    }
    if (data.containsKey('bank')) {
      context.handle(
        _bankMeta,
        bank.isAcceptableOrUnknown(data['bank']!, _bankMeta),
      );
    }
    if (data.containsKey('account_last4')) {
      context.handle(
        _accountLast4Meta,
        accountLast4.isAcceptableOrUnknown(
          data['account_last4']!,
          _accountLast4Meta,
        ),
      );
    }
    if (data.containsKey('counterparty')) {
      context.handle(
        _counterpartyMeta,
        counterparty.isAcceptableOrUnknown(
          data['counterparty']!,
          _counterpartyMeta,
        ),
      );
    }
    if (data.containsKey('upi_id')) {
      context.handle(
        _upiIdMeta,
        upiId.isAcceptableOrUnknown(data['upi_id']!, _upiIdMeta),
      );
    }
    if (data.containsKey('reference')) {
      context.handle(
        _referenceMeta,
        reference.isAcceptableOrUnknown(data['reference']!, _referenceMeta),
      );
    }
    if (data.containsKey('method')) {
      context.handle(
        _methodMeta,
        method.isAcceptableOrUnknown(data['method']!, _methodMeta),
      );
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    }
    if (data.containsKey('external_id')) {
      context.handle(
        _externalIdMeta,
        externalId.isAcceptableOrUnknown(data['external_id']!, _externalIdMeta),
      );
    }
    if (data.containsKey('balance_paise')) {
      context.handle(
        _balancePaiseMeta,
        balancePaise.isAcceptableOrUnknown(
          data['balance_paise']!,
          _balancePaiseMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SourceEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SourceEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sender: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender'],
      )!,
      inboxId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}inbox_id'],
      ),
      fingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fingerprint'],
      )!,
      receivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}received_at'],
      )!,
      outcome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outcome'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      ),
      bundleVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bundle_version'],
      ),
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      ),
      templateRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}template_rev'],
      ),
      amountPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paise'],
      ),
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      ),
      bank: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bank'],
      ),
      accountLast4: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_last4'],
      ),
      counterparty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterparty'],
      ),
      upiId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upi_id'],
      ),
      reference: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference'],
      ),
      method: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}method'],
      ),
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      )!,
      externalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_id'],
      ),
      balancePaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}balance_paise'],
      ),
    );
  }

  @override
  $SourceEventsTable createAlias(String alias) {
    return $SourceEventsTable(attachedDatabase, alias);
  }
}

class SourceEvent extends DataClass implements Insertable<SourceEvent> {
  final int id;
  final String sender;
  final int? inboxId;
  final String fingerprint;
  final DateTime receivedAt;

  /// `parsed`, `rejected` or `unknown`.
  final String outcome;
  final String? reason;
  final int? bundleVersion;
  final String? templateId;
  final int? templateRev;
  final int? amountPaise;
  final String? direction;
  final DateTime? occurredAt;
  final String? bank;
  final String? accountLast4;
  final String? counterparty;
  final String? upiId;
  final String? reference;
  final String? method;

  /// `Channel.name`: where the message came from.
  final String channel;

  /// The Gmail message id or notification key; null for SMS.
  final String? externalId;

  /// The available balance the message quoted for its account, in paise.
  final int? balancePaise;
  const SourceEvent({
    required this.id,
    required this.sender,
    this.inboxId,
    required this.fingerprint,
    required this.receivedAt,
    required this.outcome,
    this.reason,
    this.bundleVersion,
    this.templateId,
    this.templateRev,
    this.amountPaise,
    this.direction,
    this.occurredAt,
    this.bank,
    this.accountLast4,
    this.counterparty,
    this.upiId,
    this.reference,
    this.method,
    required this.channel,
    this.externalId,
    this.balancePaise,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['sender'] = Variable<String>(sender);
    if (!nullToAbsent || inboxId != null) {
      map['inbox_id'] = Variable<int>(inboxId);
    }
    map['fingerprint'] = Variable<String>(fingerprint);
    map['received_at'] = Variable<DateTime>(receivedAt);
    map['outcome'] = Variable<String>(outcome);
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    if (!nullToAbsent || bundleVersion != null) {
      map['bundle_version'] = Variable<int>(bundleVersion);
    }
    if (!nullToAbsent || templateId != null) {
      map['template_id'] = Variable<String>(templateId);
    }
    if (!nullToAbsent || templateRev != null) {
      map['template_rev'] = Variable<int>(templateRev);
    }
    if (!nullToAbsent || amountPaise != null) {
      map['amount_paise'] = Variable<int>(amountPaise);
    }
    if (!nullToAbsent || direction != null) {
      map['direction'] = Variable<String>(direction);
    }
    if (!nullToAbsent || occurredAt != null) {
      map['occurred_at'] = Variable<DateTime>(occurredAt);
    }
    if (!nullToAbsent || bank != null) {
      map['bank'] = Variable<String>(bank);
    }
    if (!nullToAbsent || accountLast4 != null) {
      map['account_last4'] = Variable<String>(accountLast4);
    }
    if (!nullToAbsent || counterparty != null) {
      map['counterparty'] = Variable<String>(counterparty);
    }
    if (!nullToAbsent || upiId != null) {
      map['upi_id'] = Variable<String>(upiId);
    }
    if (!nullToAbsent || reference != null) {
      map['reference'] = Variable<String>(reference);
    }
    if (!nullToAbsent || method != null) {
      map['method'] = Variable<String>(method);
    }
    map['channel'] = Variable<String>(channel);
    if (!nullToAbsent || externalId != null) {
      map['external_id'] = Variable<String>(externalId);
    }
    if (!nullToAbsent || balancePaise != null) {
      map['balance_paise'] = Variable<int>(balancePaise);
    }
    return map;
  }

  SourceEventsCompanion toCompanion(bool nullToAbsent) {
    return SourceEventsCompanion(
      id: Value(id),
      sender: Value(sender),
      inboxId: inboxId == null && nullToAbsent
          ? const Value.absent()
          : Value(inboxId),
      fingerprint: Value(fingerprint),
      receivedAt: Value(receivedAt),
      outcome: Value(outcome),
      reason: reason == null && nullToAbsent
          ? const Value.absent()
          : Value(reason),
      bundleVersion: bundleVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(bundleVersion),
      templateId: templateId == null && nullToAbsent
          ? const Value.absent()
          : Value(templateId),
      templateRev: templateRev == null && nullToAbsent
          ? const Value.absent()
          : Value(templateRev),
      amountPaise: amountPaise == null && nullToAbsent
          ? const Value.absent()
          : Value(amountPaise),
      direction: direction == null && nullToAbsent
          ? const Value.absent()
          : Value(direction),
      occurredAt: occurredAt == null && nullToAbsent
          ? const Value.absent()
          : Value(occurredAt),
      bank: bank == null && nullToAbsent ? const Value.absent() : Value(bank),
      accountLast4: accountLast4 == null && nullToAbsent
          ? const Value.absent()
          : Value(accountLast4),
      counterparty: counterparty == null && nullToAbsent
          ? const Value.absent()
          : Value(counterparty),
      upiId: upiId == null && nullToAbsent
          ? const Value.absent()
          : Value(upiId),
      reference: reference == null && nullToAbsent
          ? const Value.absent()
          : Value(reference),
      method: method == null && nullToAbsent
          ? const Value.absent()
          : Value(method),
      channel: Value(channel),
      externalId: externalId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalId),
      balancePaise: balancePaise == null && nullToAbsent
          ? const Value.absent()
          : Value(balancePaise),
    );
  }

  factory SourceEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SourceEvent(
      id: serializer.fromJson<int>(json['id']),
      sender: serializer.fromJson<String>(json['sender']),
      inboxId: serializer.fromJson<int?>(json['inboxId']),
      fingerprint: serializer.fromJson<String>(json['fingerprint']),
      receivedAt: serializer.fromJson<DateTime>(json['receivedAt']),
      outcome: serializer.fromJson<String>(json['outcome']),
      reason: serializer.fromJson<String?>(json['reason']),
      bundleVersion: serializer.fromJson<int?>(json['bundleVersion']),
      templateId: serializer.fromJson<String?>(json['templateId']),
      templateRev: serializer.fromJson<int?>(json['templateRev']),
      amountPaise: serializer.fromJson<int?>(json['amountPaise']),
      direction: serializer.fromJson<String?>(json['direction']),
      occurredAt: serializer.fromJson<DateTime?>(json['occurredAt']),
      bank: serializer.fromJson<String?>(json['bank']),
      accountLast4: serializer.fromJson<String?>(json['accountLast4']),
      counterparty: serializer.fromJson<String?>(json['counterparty']),
      upiId: serializer.fromJson<String?>(json['upiId']),
      reference: serializer.fromJson<String?>(json['reference']),
      method: serializer.fromJson<String?>(json['method']),
      channel: serializer.fromJson<String>(json['channel']),
      externalId: serializer.fromJson<String?>(json['externalId']),
      balancePaise: serializer.fromJson<int?>(json['balancePaise']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sender': serializer.toJson<String>(sender),
      'inboxId': serializer.toJson<int?>(inboxId),
      'fingerprint': serializer.toJson<String>(fingerprint),
      'receivedAt': serializer.toJson<DateTime>(receivedAt),
      'outcome': serializer.toJson<String>(outcome),
      'reason': serializer.toJson<String?>(reason),
      'bundleVersion': serializer.toJson<int?>(bundleVersion),
      'templateId': serializer.toJson<String?>(templateId),
      'templateRev': serializer.toJson<int?>(templateRev),
      'amountPaise': serializer.toJson<int?>(amountPaise),
      'direction': serializer.toJson<String?>(direction),
      'occurredAt': serializer.toJson<DateTime?>(occurredAt),
      'bank': serializer.toJson<String?>(bank),
      'accountLast4': serializer.toJson<String?>(accountLast4),
      'counterparty': serializer.toJson<String?>(counterparty),
      'upiId': serializer.toJson<String?>(upiId),
      'reference': serializer.toJson<String?>(reference),
      'method': serializer.toJson<String?>(method),
      'channel': serializer.toJson<String>(channel),
      'externalId': serializer.toJson<String?>(externalId),
      'balancePaise': serializer.toJson<int?>(balancePaise),
    };
  }

  SourceEvent copyWith({
    int? id,
    String? sender,
    Value<int?> inboxId = const Value.absent(),
    String? fingerprint,
    DateTime? receivedAt,
    String? outcome,
    Value<String?> reason = const Value.absent(),
    Value<int?> bundleVersion = const Value.absent(),
    Value<String?> templateId = const Value.absent(),
    Value<int?> templateRev = const Value.absent(),
    Value<int?> amountPaise = const Value.absent(),
    Value<String?> direction = const Value.absent(),
    Value<DateTime?> occurredAt = const Value.absent(),
    Value<String?> bank = const Value.absent(),
    Value<String?> accountLast4 = const Value.absent(),
    Value<String?> counterparty = const Value.absent(),
    Value<String?> upiId = const Value.absent(),
    Value<String?> reference = const Value.absent(),
    Value<String?> method = const Value.absent(),
    String? channel,
    Value<String?> externalId = const Value.absent(),
    Value<int?> balancePaise = const Value.absent(),
  }) => SourceEvent(
    id: id ?? this.id,
    sender: sender ?? this.sender,
    inboxId: inboxId.present ? inboxId.value : this.inboxId,
    fingerprint: fingerprint ?? this.fingerprint,
    receivedAt: receivedAt ?? this.receivedAt,
    outcome: outcome ?? this.outcome,
    reason: reason.present ? reason.value : this.reason,
    bundleVersion: bundleVersion.present
        ? bundleVersion.value
        : this.bundleVersion,
    templateId: templateId.present ? templateId.value : this.templateId,
    templateRev: templateRev.present ? templateRev.value : this.templateRev,
    amountPaise: amountPaise.present ? amountPaise.value : this.amountPaise,
    direction: direction.present ? direction.value : this.direction,
    occurredAt: occurredAt.present ? occurredAt.value : this.occurredAt,
    bank: bank.present ? bank.value : this.bank,
    accountLast4: accountLast4.present ? accountLast4.value : this.accountLast4,
    counterparty: counterparty.present ? counterparty.value : this.counterparty,
    upiId: upiId.present ? upiId.value : this.upiId,
    reference: reference.present ? reference.value : this.reference,
    method: method.present ? method.value : this.method,
    channel: channel ?? this.channel,
    externalId: externalId.present ? externalId.value : this.externalId,
    balancePaise: balancePaise.present ? balancePaise.value : this.balancePaise,
  );
  SourceEvent copyWithCompanion(SourceEventsCompanion data) {
    return SourceEvent(
      id: data.id.present ? data.id.value : this.id,
      sender: data.sender.present ? data.sender.value : this.sender,
      inboxId: data.inboxId.present ? data.inboxId.value : this.inboxId,
      fingerprint: data.fingerprint.present
          ? data.fingerprint.value
          : this.fingerprint,
      receivedAt: data.receivedAt.present
          ? data.receivedAt.value
          : this.receivedAt,
      outcome: data.outcome.present ? data.outcome.value : this.outcome,
      reason: data.reason.present ? data.reason.value : this.reason,
      bundleVersion: data.bundleVersion.present
          ? data.bundleVersion.value
          : this.bundleVersion,
      templateId: data.templateId.present
          ? data.templateId.value
          : this.templateId,
      templateRev: data.templateRev.present
          ? data.templateRev.value
          : this.templateRev,
      amountPaise: data.amountPaise.present
          ? data.amountPaise.value
          : this.amountPaise,
      direction: data.direction.present ? data.direction.value : this.direction,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      bank: data.bank.present ? data.bank.value : this.bank,
      accountLast4: data.accountLast4.present
          ? data.accountLast4.value
          : this.accountLast4,
      counterparty: data.counterparty.present
          ? data.counterparty.value
          : this.counterparty,
      upiId: data.upiId.present ? data.upiId.value : this.upiId,
      reference: data.reference.present ? data.reference.value : this.reference,
      method: data.method.present ? data.method.value : this.method,
      channel: data.channel.present ? data.channel.value : this.channel,
      externalId: data.externalId.present
          ? data.externalId.value
          : this.externalId,
      balancePaise: data.balancePaise.present
          ? data.balancePaise.value
          : this.balancePaise,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SourceEvent(')
          ..write('id: $id, ')
          ..write('sender: $sender, ')
          ..write('inboxId: $inboxId, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('receivedAt: $receivedAt, ')
          ..write('outcome: $outcome, ')
          ..write('reason: $reason, ')
          ..write('bundleVersion: $bundleVersion, ')
          ..write('templateId: $templateId, ')
          ..write('templateRev: $templateRev, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('direction: $direction, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('bank: $bank, ')
          ..write('accountLast4: $accountLast4, ')
          ..write('counterparty: $counterparty, ')
          ..write('upiId: $upiId, ')
          ..write('reference: $reference, ')
          ..write('method: $method, ')
          ..write('channel: $channel, ')
          ..write('externalId: $externalId, ')
          ..write('balancePaise: $balancePaise')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sender,
    inboxId,
    fingerprint,
    receivedAt,
    outcome,
    reason,
    bundleVersion,
    templateId,
    templateRev,
    amountPaise,
    direction,
    occurredAt,
    bank,
    accountLast4,
    counterparty,
    upiId,
    reference,
    method,
    channel,
    externalId,
    balancePaise,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SourceEvent &&
          other.id == this.id &&
          other.sender == this.sender &&
          other.inboxId == this.inboxId &&
          other.fingerprint == this.fingerprint &&
          other.receivedAt == this.receivedAt &&
          other.outcome == this.outcome &&
          other.reason == this.reason &&
          other.bundleVersion == this.bundleVersion &&
          other.templateId == this.templateId &&
          other.templateRev == this.templateRev &&
          other.amountPaise == this.amountPaise &&
          other.direction == this.direction &&
          other.occurredAt == this.occurredAt &&
          other.bank == this.bank &&
          other.accountLast4 == this.accountLast4 &&
          other.counterparty == this.counterparty &&
          other.upiId == this.upiId &&
          other.reference == this.reference &&
          other.method == this.method &&
          other.channel == this.channel &&
          other.externalId == this.externalId &&
          other.balancePaise == this.balancePaise);
}

class SourceEventsCompanion extends UpdateCompanion<SourceEvent> {
  final Value<int> id;
  final Value<String> sender;
  final Value<int?> inboxId;
  final Value<String> fingerprint;
  final Value<DateTime> receivedAt;
  final Value<String> outcome;
  final Value<String?> reason;
  final Value<int?> bundleVersion;
  final Value<String?> templateId;
  final Value<int?> templateRev;
  final Value<int?> amountPaise;
  final Value<String?> direction;
  final Value<DateTime?> occurredAt;
  final Value<String?> bank;
  final Value<String?> accountLast4;
  final Value<String?> counterparty;
  final Value<String?> upiId;
  final Value<String?> reference;
  final Value<String?> method;
  final Value<String> channel;
  final Value<String?> externalId;
  final Value<int?> balancePaise;
  const SourceEventsCompanion({
    this.id = const Value.absent(),
    this.sender = const Value.absent(),
    this.inboxId = const Value.absent(),
    this.fingerprint = const Value.absent(),
    this.receivedAt = const Value.absent(),
    this.outcome = const Value.absent(),
    this.reason = const Value.absent(),
    this.bundleVersion = const Value.absent(),
    this.templateId = const Value.absent(),
    this.templateRev = const Value.absent(),
    this.amountPaise = const Value.absent(),
    this.direction = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.bank = const Value.absent(),
    this.accountLast4 = const Value.absent(),
    this.counterparty = const Value.absent(),
    this.upiId = const Value.absent(),
    this.reference = const Value.absent(),
    this.method = const Value.absent(),
    this.channel = const Value.absent(),
    this.externalId = const Value.absent(),
    this.balancePaise = const Value.absent(),
  });
  SourceEventsCompanion.insert({
    this.id = const Value.absent(),
    required String sender,
    this.inboxId = const Value.absent(),
    required String fingerprint,
    required DateTime receivedAt,
    required String outcome,
    this.reason = const Value.absent(),
    this.bundleVersion = const Value.absent(),
    this.templateId = const Value.absent(),
    this.templateRev = const Value.absent(),
    this.amountPaise = const Value.absent(),
    this.direction = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.bank = const Value.absent(),
    this.accountLast4 = const Value.absent(),
    this.counterparty = const Value.absent(),
    this.upiId = const Value.absent(),
    this.reference = const Value.absent(),
    this.method = const Value.absent(),
    this.channel = const Value.absent(),
    this.externalId = const Value.absent(),
    this.balancePaise = const Value.absent(),
  }) : sender = Value(sender),
       fingerprint = Value(fingerprint),
       receivedAt = Value(receivedAt),
       outcome = Value(outcome);
  static Insertable<SourceEvent> custom({
    Expression<int>? id,
    Expression<String>? sender,
    Expression<int>? inboxId,
    Expression<String>? fingerprint,
    Expression<DateTime>? receivedAt,
    Expression<String>? outcome,
    Expression<String>? reason,
    Expression<int>? bundleVersion,
    Expression<String>? templateId,
    Expression<int>? templateRev,
    Expression<int>? amountPaise,
    Expression<String>? direction,
    Expression<DateTime>? occurredAt,
    Expression<String>? bank,
    Expression<String>? accountLast4,
    Expression<String>? counterparty,
    Expression<String>? upiId,
    Expression<String>? reference,
    Expression<String>? method,
    Expression<String>? channel,
    Expression<String>? externalId,
    Expression<int>? balancePaise,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sender != null) 'sender': sender,
      if (inboxId != null) 'inbox_id': inboxId,
      if (fingerprint != null) 'fingerprint': fingerprint,
      if (receivedAt != null) 'received_at': receivedAt,
      if (outcome != null) 'outcome': outcome,
      if (reason != null) 'reason': reason,
      if (bundleVersion != null) 'bundle_version': bundleVersion,
      if (templateId != null) 'template_id': templateId,
      if (templateRev != null) 'template_rev': templateRev,
      if (amountPaise != null) 'amount_paise': amountPaise,
      if (direction != null) 'direction': direction,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (bank != null) 'bank': bank,
      if (accountLast4 != null) 'account_last4': accountLast4,
      if (counterparty != null) 'counterparty': counterparty,
      if (upiId != null) 'upi_id': upiId,
      if (reference != null) 'reference': reference,
      if (method != null) 'method': method,
      if (channel != null) 'channel': channel,
      if (externalId != null) 'external_id': externalId,
      if (balancePaise != null) 'balance_paise': balancePaise,
    });
  }

  SourceEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? sender,
    Value<int?>? inboxId,
    Value<String>? fingerprint,
    Value<DateTime>? receivedAt,
    Value<String>? outcome,
    Value<String?>? reason,
    Value<int?>? bundleVersion,
    Value<String?>? templateId,
    Value<int?>? templateRev,
    Value<int?>? amountPaise,
    Value<String?>? direction,
    Value<DateTime?>? occurredAt,
    Value<String?>? bank,
    Value<String?>? accountLast4,
    Value<String?>? counterparty,
    Value<String?>? upiId,
    Value<String?>? reference,
    Value<String?>? method,
    Value<String>? channel,
    Value<String?>? externalId,
    Value<int?>? balancePaise,
  }) {
    return SourceEventsCompanion(
      id: id ?? this.id,
      sender: sender ?? this.sender,
      inboxId: inboxId ?? this.inboxId,
      fingerprint: fingerprint ?? this.fingerprint,
      receivedAt: receivedAt ?? this.receivedAt,
      outcome: outcome ?? this.outcome,
      reason: reason ?? this.reason,
      bundleVersion: bundleVersion ?? this.bundleVersion,
      templateId: templateId ?? this.templateId,
      templateRev: templateRev ?? this.templateRev,
      amountPaise: amountPaise ?? this.amountPaise,
      direction: direction ?? this.direction,
      occurredAt: occurredAt ?? this.occurredAt,
      bank: bank ?? this.bank,
      accountLast4: accountLast4 ?? this.accountLast4,
      counterparty: counterparty ?? this.counterparty,
      upiId: upiId ?? this.upiId,
      reference: reference ?? this.reference,
      method: method ?? this.method,
      channel: channel ?? this.channel,
      externalId: externalId ?? this.externalId,
      balancePaise: balancePaise ?? this.balancePaise,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sender.present) {
      map['sender'] = Variable<String>(sender.value);
    }
    if (inboxId.present) {
      map['inbox_id'] = Variable<int>(inboxId.value);
    }
    if (fingerprint.present) {
      map['fingerprint'] = Variable<String>(fingerprint.value);
    }
    if (receivedAt.present) {
      map['received_at'] = Variable<DateTime>(receivedAt.value);
    }
    if (outcome.present) {
      map['outcome'] = Variable<String>(outcome.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (bundleVersion.present) {
      map['bundle_version'] = Variable<int>(bundleVersion.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (templateRev.present) {
      map['template_rev'] = Variable<int>(templateRev.value);
    }
    if (amountPaise.present) {
      map['amount_paise'] = Variable<int>(amountPaise.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (bank.present) {
      map['bank'] = Variable<String>(bank.value);
    }
    if (accountLast4.present) {
      map['account_last4'] = Variable<String>(accountLast4.value);
    }
    if (counterparty.present) {
      map['counterparty'] = Variable<String>(counterparty.value);
    }
    if (upiId.present) {
      map['upi_id'] = Variable<String>(upiId.value);
    }
    if (reference.present) {
      map['reference'] = Variable<String>(reference.value);
    }
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (externalId.present) {
      map['external_id'] = Variable<String>(externalId.value);
    }
    if (balancePaise.present) {
      map['balance_paise'] = Variable<int>(balancePaise.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SourceEventsCompanion(')
          ..write('id: $id, ')
          ..write('sender: $sender, ')
          ..write('inboxId: $inboxId, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('receivedAt: $receivedAt, ')
          ..write('outcome: $outcome, ')
          ..write('reason: $reason, ')
          ..write('bundleVersion: $bundleVersion, ')
          ..write('templateId: $templateId, ')
          ..write('templateRev: $templateRev, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('direction: $direction, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('bank: $bank, ')
          ..write('accountLast4: $accountLast4, ')
          ..write('counterparty: $counterparty, ')
          ..write('upiId: $upiId, ')
          ..write('reference: $reference, ')
          ..write('method: $method, ')
          ..write('channel: $channel, ')
          ..write('externalId: $externalId, ')
          ..write('balancePaise: $balancePaise')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, TxnRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _amountPaiseMeta = const VerificationMeta(
    'amountPaise',
  );
  @override
  late final GeneratedColumn<int> amountPaise = GeneratedColumn<int>(
    'amount_paise',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ledgerClassMeta = const VerificationMeta(
    'ledgerClass',
  );
  @override
  late final GeneratedColumn<String> ledgerClass = GeneratedColumn<String>(
    'ledger_class',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bankMeta = const VerificationMeta('bank');
  @override
  late final GeneratedColumn<String> bank = GeneratedColumn<String>(
    'bank',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountLast4Meta = const VerificationMeta(
    'accountLast4',
  );
  @override
  late final GeneratedColumn<String> accountLast4 = GeneratedColumn<String>(
    'account_last4',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _counterpartyMeta = const VerificationMeta(
    'counterparty',
  );
  @override
  late final GeneratedColumn<String> counterparty = GeneratedColumn<String>(
    'counterparty',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _upiIdMeta = const VerificationMeta('upiId');
  @override
  late final GeneratedColumn<String> upiId = GeneratedColumn<String>(
    'upi_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _referenceMeta = const VerificationMeta(
    'reference',
  );
  @override
  late final GeneratedColumn<String> reference = GeneratedColumn<String>(
    'reference',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
    'method',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _creditHintMeta = const VerificationMeta(
    'creditHint',
  );
  @override
  late final GeneratedColumn<String> creditHint = GeneratedColumn<String>(
    'credit_hint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    amountPaise,
    direction,
    ledgerClass,
    occurredAt,
    bank,
    accountLast4,
    counterparty,
    upiId,
    reference,
    method,
    creditHint,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<TxnRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('amount_paise')) {
      context.handle(
        _amountPaiseMeta,
        amountPaise.isAcceptableOrUnknown(
          data['amount_paise']!,
          _amountPaiseMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountPaiseMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('ledger_class')) {
      context.handle(
        _ledgerClassMeta,
        ledgerClass.isAcceptableOrUnknown(
          data['ledger_class']!,
          _ledgerClassMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ledgerClassMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('bank')) {
      context.handle(
        _bankMeta,
        bank.isAcceptableOrUnknown(data['bank']!, _bankMeta),
      );
    } else if (isInserting) {
      context.missing(_bankMeta);
    }
    if (data.containsKey('account_last4')) {
      context.handle(
        _accountLast4Meta,
        accountLast4.isAcceptableOrUnknown(
          data['account_last4']!,
          _accountLast4Meta,
        ),
      );
    }
    if (data.containsKey('counterparty')) {
      context.handle(
        _counterpartyMeta,
        counterparty.isAcceptableOrUnknown(
          data['counterparty']!,
          _counterpartyMeta,
        ),
      );
    }
    if (data.containsKey('upi_id')) {
      context.handle(
        _upiIdMeta,
        upiId.isAcceptableOrUnknown(data['upi_id']!, _upiIdMeta),
      );
    }
    if (data.containsKey('reference')) {
      context.handle(
        _referenceMeta,
        reference.isAcceptableOrUnknown(data['reference']!, _referenceMeta),
      );
    }
    if (data.containsKey('method')) {
      context.handle(
        _methodMeta,
        method.isAcceptableOrUnknown(data['method']!, _methodMeta),
      );
    } else if (isInserting) {
      context.missing(_methodMeta);
    }
    if (data.containsKey('credit_hint')) {
      context.handle(
        _creditHintMeta,
        creditHint.isAcceptableOrUnknown(data['credit_hint']!, _creditHintMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TxnRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TxnRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      amountPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paise'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      )!,
      ledgerClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_class'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      )!,
      bank: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bank'],
      )!,
      accountLast4: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_last4'],
      ),
      counterparty: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterparty'],
      ),
      upiId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upi_id'],
      ),
      reference: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference'],
      ),
      method: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}method'],
      )!,
      creditHint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credit_hint'],
      ),
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }
}

class TxnRow extends DataClass implements Insertable<TxnRow> {
  final int id;
  final int amountPaise;
  final String direction;
  final String ledgerClass;
  final DateTime occurredAt;
  final String bank;
  final String? accountLast4;
  final String? counterparty;
  final String? upiId;
  final String? reference;
  final String method;

  /// `CreditHint.name` of a credit whose wording names what it is.
  final String? creditHint;
  const TxnRow({
    required this.id,
    required this.amountPaise,
    required this.direction,
    required this.ledgerClass,
    required this.occurredAt,
    required this.bank,
    this.accountLast4,
    this.counterparty,
    this.upiId,
    this.reference,
    required this.method,
    this.creditHint,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['amount_paise'] = Variable<int>(amountPaise);
    map['direction'] = Variable<String>(direction);
    map['ledger_class'] = Variable<String>(ledgerClass);
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    map['bank'] = Variable<String>(bank);
    if (!nullToAbsent || accountLast4 != null) {
      map['account_last4'] = Variable<String>(accountLast4);
    }
    if (!nullToAbsent || counterparty != null) {
      map['counterparty'] = Variable<String>(counterparty);
    }
    if (!nullToAbsent || upiId != null) {
      map['upi_id'] = Variable<String>(upiId);
    }
    if (!nullToAbsent || reference != null) {
      map['reference'] = Variable<String>(reference);
    }
    map['method'] = Variable<String>(method);
    if (!nullToAbsent || creditHint != null) {
      map['credit_hint'] = Variable<String>(creditHint);
    }
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      amountPaise: Value(amountPaise),
      direction: Value(direction),
      ledgerClass: Value(ledgerClass),
      occurredAt: Value(occurredAt),
      bank: Value(bank),
      accountLast4: accountLast4 == null && nullToAbsent
          ? const Value.absent()
          : Value(accountLast4),
      counterparty: counterparty == null && nullToAbsent
          ? const Value.absent()
          : Value(counterparty),
      upiId: upiId == null && nullToAbsent
          ? const Value.absent()
          : Value(upiId),
      reference: reference == null && nullToAbsent
          ? const Value.absent()
          : Value(reference),
      method: Value(method),
      creditHint: creditHint == null && nullToAbsent
          ? const Value.absent()
          : Value(creditHint),
    );
  }

  factory TxnRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TxnRow(
      id: serializer.fromJson<int>(json['id']),
      amountPaise: serializer.fromJson<int>(json['amountPaise']),
      direction: serializer.fromJson<String>(json['direction']),
      ledgerClass: serializer.fromJson<String>(json['ledgerClass']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
      bank: serializer.fromJson<String>(json['bank']),
      accountLast4: serializer.fromJson<String?>(json['accountLast4']),
      counterparty: serializer.fromJson<String?>(json['counterparty']),
      upiId: serializer.fromJson<String?>(json['upiId']),
      reference: serializer.fromJson<String?>(json['reference']),
      method: serializer.fromJson<String>(json['method']),
      creditHint: serializer.fromJson<String?>(json['creditHint']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'amountPaise': serializer.toJson<int>(amountPaise),
      'direction': serializer.toJson<String>(direction),
      'ledgerClass': serializer.toJson<String>(ledgerClass),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
      'bank': serializer.toJson<String>(bank),
      'accountLast4': serializer.toJson<String?>(accountLast4),
      'counterparty': serializer.toJson<String?>(counterparty),
      'upiId': serializer.toJson<String?>(upiId),
      'reference': serializer.toJson<String?>(reference),
      'method': serializer.toJson<String>(method),
      'creditHint': serializer.toJson<String?>(creditHint),
    };
  }

  TxnRow copyWith({
    int? id,
    int? amountPaise,
    String? direction,
    String? ledgerClass,
    DateTime? occurredAt,
    String? bank,
    Value<String?> accountLast4 = const Value.absent(),
    Value<String?> counterparty = const Value.absent(),
    Value<String?> upiId = const Value.absent(),
    Value<String?> reference = const Value.absent(),
    String? method,
    Value<String?> creditHint = const Value.absent(),
  }) => TxnRow(
    id: id ?? this.id,
    amountPaise: amountPaise ?? this.amountPaise,
    direction: direction ?? this.direction,
    ledgerClass: ledgerClass ?? this.ledgerClass,
    occurredAt: occurredAt ?? this.occurredAt,
    bank: bank ?? this.bank,
    accountLast4: accountLast4.present ? accountLast4.value : this.accountLast4,
    counterparty: counterparty.present ? counterparty.value : this.counterparty,
    upiId: upiId.present ? upiId.value : this.upiId,
    reference: reference.present ? reference.value : this.reference,
    method: method ?? this.method,
    creditHint: creditHint.present ? creditHint.value : this.creditHint,
  );
  TxnRow copyWithCompanion(TransactionsCompanion data) {
    return TxnRow(
      id: data.id.present ? data.id.value : this.id,
      amountPaise: data.amountPaise.present
          ? data.amountPaise.value
          : this.amountPaise,
      direction: data.direction.present ? data.direction.value : this.direction,
      ledgerClass: data.ledgerClass.present
          ? data.ledgerClass.value
          : this.ledgerClass,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      bank: data.bank.present ? data.bank.value : this.bank,
      accountLast4: data.accountLast4.present
          ? data.accountLast4.value
          : this.accountLast4,
      counterparty: data.counterparty.present
          ? data.counterparty.value
          : this.counterparty,
      upiId: data.upiId.present ? data.upiId.value : this.upiId,
      reference: data.reference.present ? data.reference.value : this.reference,
      method: data.method.present ? data.method.value : this.method,
      creditHint: data.creditHint.present
          ? data.creditHint.value
          : this.creditHint,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TxnRow(')
          ..write('id: $id, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('direction: $direction, ')
          ..write('ledgerClass: $ledgerClass, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('bank: $bank, ')
          ..write('accountLast4: $accountLast4, ')
          ..write('counterparty: $counterparty, ')
          ..write('upiId: $upiId, ')
          ..write('reference: $reference, ')
          ..write('method: $method, ')
          ..write('creditHint: $creditHint')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    amountPaise,
    direction,
    ledgerClass,
    occurredAt,
    bank,
    accountLast4,
    counterparty,
    upiId,
    reference,
    method,
    creditHint,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TxnRow &&
          other.id == this.id &&
          other.amountPaise == this.amountPaise &&
          other.direction == this.direction &&
          other.ledgerClass == this.ledgerClass &&
          other.occurredAt == this.occurredAt &&
          other.bank == this.bank &&
          other.accountLast4 == this.accountLast4 &&
          other.counterparty == this.counterparty &&
          other.upiId == this.upiId &&
          other.reference == this.reference &&
          other.method == this.method &&
          other.creditHint == this.creditHint);
}

class TransactionsCompanion extends UpdateCompanion<TxnRow> {
  final Value<int> id;
  final Value<int> amountPaise;
  final Value<String> direction;
  final Value<String> ledgerClass;
  final Value<DateTime> occurredAt;
  final Value<String> bank;
  final Value<String?> accountLast4;
  final Value<String?> counterparty;
  final Value<String?> upiId;
  final Value<String?> reference;
  final Value<String> method;
  final Value<String?> creditHint;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.amountPaise = const Value.absent(),
    this.direction = const Value.absent(),
    this.ledgerClass = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.bank = const Value.absent(),
    this.accountLast4 = const Value.absent(),
    this.counterparty = const Value.absent(),
    this.upiId = const Value.absent(),
    this.reference = const Value.absent(),
    this.method = const Value.absent(),
    this.creditHint = const Value.absent(),
  });
  TransactionsCompanion.insert({
    this.id = const Value.absent(),
    required int amountPaise,
    required String direction,
    required String ledgerClass,
    required DateTime occurredAt,
    required String bank,
    this.accountLast4 = const Value.absent(),
    this.counterparty = const Value.absent(),
    this.upiId = const Value.absent(),
    this.reference = const Value.absent(),
    required String method,
    this.creditHint = const Value.absent(),
  }) : amountPaise = Value(amountPaise),
       direction = Value(direction),
       ledgerClass = Value(ledgerClass),
       occurredAt = Value(occurredAt),
       bank = Value(bank),
       method = Value(method);
  static Insertable<TxnRow> custom({
    Expression<int>? id,
    Expression<int>? amountPaise,
    Expression<String>? direction,
    Expression<String>? ledgerClass,
    Expression<DateTime>? occurredAt,
    Expression<String>? bank,
    Expression<String>? accountLast4,
    Expression<String>? counterparty,
    Expression<String>? upiId,
    Expression<String>? reference,
    Expression<String>? method,
    Expression<String>? creditHint,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (amountPaise != null) 'amount_paise': amountPaise,
      if (direction != null) 'direction': direction,
      if (ledgerClass != null) 'ledger_class': ledgerClass,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (bank != null) 'bank': bank,
      if (accountLast4 != null) 'account_last4': accountLast4,
      if (counterparty != null) 'counterparty': counterparty,
      if (upiId != null) 'upi_id': upiId,
      if (reference != null) 'reference': reference,
      if (method != null) 'method': method,
      if (creditHint != null) 'credit_hint': creditHint,
    });
  }

  TransactionsCompanion copyWith({
    Value<int>? id,
    Value<int>? amountPaise,
    Value<String>? direction,
    Value<String>? ledgerClass,
    Value<DateTime>? occurredAt,
    Value<String>? bank,
    Value<String?>? accountLast4,
    Value<String?>? counterparty,
    Value<String?>? upiId,
    Value<String?>? reference,
    Value<String>? method,
    Value<String?>? creditHint,
  }) {
    return TransactionsCompanion(
      id: id ?? this.id,
      amountPaise: amountPaise ?? this.amountPaise,
      direction: direction ?? this.direction,
      ledgerClass: ledgerClass ?? this.ledgerClass,
      occurredAt: occurredAt ?? this.occurredAt,
      bank: bank ?? this.bank,
      accountLast4: accountLast4 ?? this.accountLast4,
      counterparty: counterparty ?? this.counterparty,
      upiId: upiId ?? this.upiId,
      reference: reference ?? this.reference,
      method: method ?? this.method,
      creditHint: creditHint ?? this.creditHint,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (amountPaise.present) {
      map['amount_paise'] = Variable<int>(amountPaise.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (ledgerClass.present) {
      map['ledger_class'] = Variable<String>(ledgerClass.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (bank.present) {
      map['bank'] = Variable<String>(bank.value);
    }
    if (accountLast4.present) {
      map['account_last4'] = Variable<String>(accountLast4.value);
    }
    if (counterparty.present) {
      map['counterparty'] = Variable<String>(counterparty.value);
    }
    if (upiId.present) {
      map['upi_id'] = Variable<String>(upiId.value);
    }
    if (reference.present) {
      map['reference'] = Variable<String>(reference.value);
    }
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (creditHint.present) {
      map['credit_hint'] = Variable<String>(creditHint.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('direction: $direction, ')
          ..write('ledgerClass: $ledgerClass, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('bank: $bank, ')
          ..write('accountLast4: $accountLast4, ')
          ..write('counterparty: $counterparty, ')
          ..write('upiId: $upiId, ')
          ..write('reference: $reference, ')
          ..write('method: $method, ')
          ..write('creditHint: $creditHint')
          ..write(')'))
        .toString();
  }
}

class $TxnEventsTable extends TxnEvents
    with TableInfo<$TxnEventsTable, TxnEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TxnEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _txnIdMeta = const VerificationMeta('txnId');
  @override
  late final GeneratedColumn<int> txnId = GeneratedColumn<int>(
    'txn_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<int> eventId = GeneratedColumn<int>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [txnId, eventId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'txn_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<TxnEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('txn_id')) {
      context.handle(
        _txnIdMeta,
        txnId.isAcceptableOrUnknown(data['txn_id']!, _txnIdMeta),
      );
    } else if (isInserting) {
      context.missing(_txnIdMeta);
    }
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {txnId, eventId};
  @override
  TxnEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TxnEvent(
      txnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}txn_id'],
      )!,
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}event_id'],
      )!,
    );
  }

  @override
  $TxnEventsTable createAlias(String alias) {
    return $TxnEventsTable(attachedDatabase, alias);
  }
}

class TxnEvent extends DataClass implements Insertable<TxnEvent> {
  final int txnId;
  final int eventId;
  const TxnEvent({required this.txnId, required this.eventId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['txn_id'] = Variable<int>(txnId);
    map['event_id'] = Variable<int>(eventId);
    return map;
  }

  TxnEventsCompanion toCompanion(bool nullToAbsent) {
    return TxnEventsCompanion(txnId: Value(txnId), eventId: Value(eventId));
  }

  factory TxnEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TxnEvent(
      txnId: serializer.fromJson<int>(json['txnId']),
      eventId: serializer.fromJson<int>(json['eventId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'txnId': serializer.toJson<int>(txnId),
      'eventId': serializer.toJson<int>(eventId),
    };
  }

  TxnEvent copyWith({int? txnId, int? eventId}) =>
      TxnEvent(txnId: txnId ?? this.txnId, eventId: eventId ?? this.eventId);
  TxnEvent copyWithCompanion(TxnEventsCompanion data) {
    return TxnEvent(
      txnId: data.txnId.present ? data.txnId.value : this.txnId,
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TxnEvent(')
          ..write('txnId: $txnId, ')
          ..write('eventId: $eventId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(txnId, eventId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TxnEvent &&
          other.txnId == this.txnId &&
          other.eventId == this.eventId);
}

class TxnEventsCompanion extends UpdateCompanion<TxnEvent> {
  final Value<int> txnId;
  final Value<int> eventId;
  final Value<int> rowid;
  const TxnEventsCompanion({
    this.txnId = const Value.absent(),
    this.eventId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TxnEventsCompanion.insert({
    required int txnId,
    required int eventId,
    this.rowid = const Value.absent(),
  }) : txnId = Value(txnId),
       eventId = Value(eventId);
  static Insertable<TxnEvent> custom({
    Expression<int>? txnId,
    Expression<int>? eventId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (txnId != null) 'txn_id': txnId,
      if (eventId != null) 'event_id': eventId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TxnEventsCompanion copyWith({
    Value<int>? txnId,
    Value<int>? eventId,
    Value<int>? rowid,
  }) {
    return TxnEventsCompanion(
      txnId: txnId ?? this.txnId,
      eventId: eventId ?? this.eventId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (txnId.present) {
      map['txn_id'] = Variable<int>(txnId.value);
    }
    if (eventId.present) {
      map['event_id'] = Variable<int>(eventId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TxnEventsCompanion(')
          ..write('txnId: $txnId, ')
          ..write('eventId: $eventId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $IngestStatsTable extends IngestStats
    with TableInfo<$IngestStatsTable, IngestStat> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $IngestStatsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kind, count];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ingest_stats';
  @override
  VerificationContext validateIntegrity(
    Insertable<IngestStat> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind};
  @override
  IngestStat map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return IngestStat(
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
    );
  }

  @override
  $IngestStatsTable createAlias(String alias) {
    return $IngestStatsTable(attachedDatabase, alias);
  }
}

class IngestStat extends DataClass implements Insertable<IngestStat> {
  /// `NonFinancialKind.name`.
  final String kind;
  final int count;
  const IngestStat({required this.kind, required this.count});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kind'] = Variable<String>(kind);
    map['count'] = Variable<int>(count);
    return map;
  }

  IngestStatsCompanion toCompanion(bool nullToAbsent) {
    return IngestStatsCompanion(kind: Value(kind), count: Value(count));
  }

  factory IngestStat.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return IngestStat(
      kind: serializer.fromJson<String>(json['kind']),
      count: serializer.fromJson<int>(json['count']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(kind),
      'count': serializer.toJson<int>(count),
    };
  }

  IngestStat copyWith({String? kind, int? count}) =>
      IngestStat(kind: kind ?? this.kind, count: count ?? this.count);
  IngestStat copyWithCompanion(IngestStatsCompanion data) {
    return IngestStat(
      kind: data.kind.present ? data.kind.value : this.kind,
      count: data.count.present ? data.count.value : this.count,
    );
  }

  @override
  String toString() {
    return (StringBuffer('IngestStat(')
          ..write('kind: $kind, ')
          ..write('count: $count')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, count);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IngestStat &&
          other.kind == this.kind &&
          other.count == this.count);
}

class IngestStatsCompanion extends UpdateCompanion<IngestStat> {
  final Value<String> kind;
  final Value<int> count;
  final Value<int> rowid;
  const IngestStatsCompanion({
    this.kind = const Value.absent(),
    this.count = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  IngestStatsCompanion.insert({
    required String kind,
    required int count,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       count = Value(count);
  static Insertable<IngestStat> custom({
    Expression<String>? kind,
    Expression<int>? count,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (count != null) 'count': count,
      if (rowid != null) 'rowid': rowid,
    });
  }

  IngestStatsCompanion copyWith({
    Value<String>? kind,
    Value<int>? count,
    Value<int>? rowid,
  }) {
    return IngestStatsCompanion(
      kind: kind ?? this.kind,
      count: count ?? this.count,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('IngestStatsCompanion(')
          ..write('kind: $kind, ')
          ..write('count: $count, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CursorsTable extends Cursors with TableInfo<$CursorsTable, Cursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<int> value = GeneratedColumn<int>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [name, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  Cursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cursor(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $CursorsTable createAlias(String alias) {
    return $CursorsTable(attachedDatabase, alias);
  }
}

class Cursor extends DataClass implements Insertable<Cursor> {
  final String name;
  final int value;
  const Cursor({required this.name, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['value'] = Variable<int>(value);
    return map;
  }

  CursorsCompanion toCompanion(bool nullToAbsent) {
    return CursorsCompanion(name: Value(name), value: Value(value));
  }

  factory Cursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cursor(
      name: serializer.fromJson<String>(json['name']),
      value: serializer.fromJson<int>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'value': serializer.toJson<int>(value),
    };
  }

  Cursor copyWith({String? name, int? value}) =>
      Cursor(name: name ?? this.name, value: value ?? this.value);
  Cursor copyWithCompanion(CursorsCompanion data) {
    return Cursor(
      name: data.name.present ? data.name.value : this.name,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cursor(')
          ..write('name: $name, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cursor && other.name == this.name && other.value == this.value);
}

class CursorsCompanion extends UpdateCompanion<Cursor> {
  final Value<String> name;
  final Value<int> value;
  final Value<int> rowid;
  const CursorsCompanion({
    this.name = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CursorsCompanion.insert({
    required String name,
    required int value,
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       value = Value(value);
  static Insertable<Cursor> custom({
    Expression<String>? name,
    Expression<int>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CursorsCompanion copyWith({
    Value<String>? name,
    Value<int>? value,
    Value<int>? rowid,
  }) {
    return CursorsCompanion(
      name: name ?? this.name,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (value.present) {
      map['value'] = Variable<int>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CursorsCompanion(')
          ..write('name: $name, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetsTable extends Budgets with TableInfo<$BudgetsTable, BudgetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _monthlyPaiseMeta = const VerificationMeta(
    'monthlyPaise',
  );
  @override
  late final GeneratedColumn<int> monthlyPaise = GeneratedColumn<int>(
    'monthly_paise',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [category, monthlyPaise];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budgets';
  @override
  VerificationContext validateIntegrity(
    Insertable<BudgetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('monthly_paise')) {
      context.handle(
        _monthlyPaiseMeta,
        monthlyPaise.isAcceptableOrUnknown(
          data['monthly_paise']!,
          _monthlyPaiseMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_monthlyPaiseMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {category};
  @override
  BudgetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BudgetRow(
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      monthlyPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}monthly_paise'],
      )!,
    );
  }

  @override
  $BudgetsTable createAlias(String alias) {
    return $BudgetsTable(attachedDatabase, alias);
  }
}

class BudgetRow extends DataClass implements Insertable<BudgetRow> {
  final String category;
  final int monthlyPaise;
  const BudgetRow({required this.category, required this.monthlyPaise});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['category'] = Variable<String>(category);
    map['monthly_paise'] = Variable<int>(monthlyPaise);
    return map;
  }

  BudgetsCompanion toCompanion(bool nullToAbsent) {
    return BudgetsCompanion(
      category: Value(category),
      monthlyPaise: Value(monthlyPaise),
    );
  }

  factory BudgetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BudgetRow(
      category: serializer.fromJson<String>(json['category']),
      monthlyPaise: serializer.fromJson<int>(json['monthlyPaise']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'category': serializer.toJson<String>(category),
      'monthlyPaise': serializer.toJson<int>(monthlyPaise),
    };
  }

  BudgetRow copyWith({String? category, int? monthlyPaise}) => BudgetRow(
    category: category ?? this.category,
    monthlyPaise: monthlyPaise ?? this.monthlyPaise,
  );
  BudgetRow copyWithCompanion(BudgetsCompanion data) {
    return BudgetRow(
      category: data.category.present ? data.category.value : this.category,
      monthlyPaise: data.monthlyPaise.present
          ? data.monthlyPaise.value
          : this.monthlyPaise,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BudgetRow(')
          ..write('category: $category, ')
          ..write('monthlyPaise: $monthlyPaise')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(category, monthlyPaise);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BudgetRow &&
          other.category == this.category &&
          other.monthlyPaise == this.monthlyPaise);
}

class BudgetsCompanion extends UpdateCompanion<BudgetRow> {
  final Value<String> category;
  final Value<int> monthlyPaise;
  final Value<int> rowid;
  const BudgetsCompanion({
    this.category = const Value.absent(),
    this.monthlyPaise = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BudgetsCompanion.insert({
    required String category,
    required int monthlyPaise,
    this.rowid = const Value.absent(),
  }) : category = Value(category),
       monthlyPaise = Value(monthlyPaise);
  static Insertable<BudgetRow> custom({
    Expression<String>? category,
    Expression<int>? monthlyPaise,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (category != null) 'category': category,
      if (monthlyPaise != null) 'monthly_paise': monthlyPaise,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BudgetsCompanion copyWith({
    Value<String>? category,
    Value<int>? monthlyPaise,
    Value<int>? rowid,
  }) {
    return BudgetsCompanion(
      category: category ?? this.category,
      monthlyPaise: monthlyPaise ?? this.monthlyPaise,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (monthlyPaise.present) {
      map['monthly_paise'] = Variable<int>(monthlyPaise.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetsCompanion(')
          ..write('category: $category, ')
          ..write('monthlyPaise: $monthlyPaise, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryRulesTable extends CategoryRules
    with TableInfo<$CategoryRulesTable, RuleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subcategoryMeta = const VerificationMeta(
    'subcategory',
  );
  @override
  late final GeneratedColumn<String> subcategory = GeneratedColumn<String>(
    'subcategory',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    pattern,
    category,
    source,
    subcategory,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<RuleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    } else if (isInserting) {
      context.missing(_patternMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('subcategory')) {
      context.handle(
        _subcategoryMeta,
        subcategory.isAcceptableOrUnknown(
          data['subcategory']!,
          _subcategoryMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pattern};
  @override
  RuleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RuleRow(
      pattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      subcategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subcategory'],
      ),
    );
  }

  @override
  $CategoryRulesTable createAlias(String alias) {
    return $CategoryRulesTable(attachedDatabase, alias);
  }
}

class RuleRow extends DataClass implements Insertable<RuleRow> {
  final String pattern;
  final String category;

  /// `you` for a rule the user made.
  final String source;

  /// The subcategory of [category]; null: none.
  final String? subcategory;
  const RuleRow({
    required this.pattern,
    required this.category,
    required this.source,
    this.subcategory,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pattern'] = Variable<String>(pattern);
    map['category'] = Variable<String>(category);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || subcategory != null) {
      map['subcategory'] = Variable<String>(subcategory);
    }
    return map;
  }

  CategoryRulesCompanion toCompanion(bool nullToAbsent) {
    return CategoryRulesCompanion(
      pattern: Value(pattern),
      category: Value(category),
      source: Value(source),
      subcategory: subcategory == null && nullToAbsent
          ? const Value.absent()
          : Value(subcategory),
    );
  }

  factory RuleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RuleRow(
      pattern: serializer.fromJson<String>(json['pattern']),
      category: serializer.fromJson<String>(json['category']),
      source: serializer.fromJson<String>(json['source']),
      subcategory: serializer.fromJson<String?>(json['subcategory']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pattern': serializer.toJson<String>(pattern),
      'category': serializer.toJson<String>(category),
      'source': serializer.toJson<String>(source),
      'subcategory': serializer.toJson<String?>(subcategory),
    };
  }

  RuleRow copyWith({
    String? pattern,
    String? category,
    String? source,
    Value<String?> subcategory = const Value.absent(),
  }) => RuleRow(
    pattern: pattern ?? this.pattern,
    category: category ?? this.category,
    source: source ?? this.source,
    subcategory: subcategory.present ? subcategory.value : this.subcategory,
  );
  RuleRow copyWithCompanion(CategoryRulesCompanion data) {
    return RuleRow(
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      category: data.category.present ? data.category.value : this.category,
      source: data.source.present ? data.source.value : this.source,
      subcategory: data.subcategory.present
          ? data.subcategory.value
          : this.subcategory,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RuleRow(')
          ..write('pattern: $pattern, ')
          ..write('category: $category, ')
          ..write('source: $source, ')
          ..write('subcategory: $subcategory')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(pattern, category, source, subcategory);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RuleRow &&
          other.pattern == this.pattern &&
          other.category == this.category &&
          other.source == this.source &&
          other.subcategory == this.subcategory);
}

class CategoryRulesCompanion extends UpdateCompanion<RuleRow> {
  final Value<String> pattern;
  final Value<String> category;
  final Value<String> source;
  final Value<String?> subcategory;
  final Value<int> rowid;
  const CategoryRulesCompanion({
    this.pattern = const Value.absent(),
    this.category = const Value.absent(),
    this.source = const Value.absent(),
    this.subcategory = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryRulesCompanion.insert({
    required String pattern,
    required String category,
    required String source,
    this.subcategory = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : pattern = Value(pattern),
       category = Value(category),
       source = Value(source);
  static Insertable<RuleRow> custom({
    Expression<String>? pattern,
    Expression<String>? category,
    Expression<String>? source,
    Expression<String>? subcategory,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pattern != null) 'pattern': pattern,
      if (category != null) 'category': category,
      if (source != null) 'source': source,
      if (subcategory != null) 'subcategory': subcategory,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryRulesCompanion copyWith({
    Value<String>? pattern,
    Value<String>? category,
    Value<String>? source,
    Value<String?>? subcategory,
    Value<int>? rowid,
  }) {
    return CategoryRulesCompanion(
      pattern: pattern ?? this.pattern,
      category: category ?? this.category,
      source: source ?? this.source,
      subcategory: subcategory ?? this.subcategory,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (subcategory.present) {
      map['subcategory'] = Variable<String>(subcategory.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRulesCompanion(')
          ..write('pattern: $pattern, ')
          ..write('category: $category, ')
          ..write('source: $source, ')
          ..write('subcategory: $subcategory, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TxnClassificationTable extends TxnClassification
    with TableInfo<$TxnClassificationTable, ClassRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TxnClassificationTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _txnIdMeta = const VerificationMeta('txnId');
  @override
  late final GeneratedColumn<int> txnId = GeneratedColumn<int>(
    'txn_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ledgerClassMeta = const VerificationMeta(
    'ledgerClass',
  );
  @override
  late final GeneratedColumn<String> ledgerClass = GeneratedColumn<String>(
    'ledger_class',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categorySourceMeta = const VerificationMeta(
    'categorySource',
  );
  @override
  late final GeneratedColumn<String> categorySource = GeneratedColumn<String>(
    'category_source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _merchantIdMeta = const VerificationMeta(
    'merchantId',
  );
  @override
  late final GeneratedColumn<String> merchantId = GeneratedColumn<String>(
    'merchant_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _patternIdMeta = const VerificationMeta(
    'patternId',
  );
  @override
  late final GeneratedColumn<String> patternId = GeneratedColumn<String>(
    'pattern_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _transferKindMeta = const VerificationMeta(
    'transferKind',
  );
  @override
  late final GeneratedColumn<String> transferKind = GeneratedColumn<String>(
    'transfer_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _linkedTxnIdMeta = const VerificationMeta(
    'linkedTxnId',
  );
  @override
  late final GeneratedColumn<int> linkedTxnId = GeneratedColumn<int>(
    'linked_txn_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unsureMeta = const VerificationMeta('unsure');
  @override
  late final GeneratedColumn<bool> unsure = GeneratedColumn<bool>(
    'unsure',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("unsure" IN (0, 1))',
    ),
  );
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<int> groupId = GeneratedColumn<int>(
    'group_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _groupRoleMeta = const VerificationMeta(
    'groupRole',
  );
  @override
  late final GeneratedColumn<String> groupRole = GeneratedColumn<String>(
    'group_role',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _effectiveAmountPaiseMeta =
      const VerificationMeta('effectiveAmountPaise');
  @override
  late final GeneratedColumn<int> effectiveAmountPaise = GeneratedColumn<int>(
    'effective_amount_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _effectiveDirectionMeta =
      const VerificationMeta('effectiveDirection');
  @override
  late final GeneratedColumn<String> effectiveDirection =
      GeneratedColumn<String>(
        'effective_direction',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _subcategoryMeta = const VerificationMeta(
    'subcategory',
  );
  @override
  late final GeneratedColumn<String> subcategory = GeneratedColumn<String>(
    'subcategory',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    txnId,
    ledgerClass,
    category,
    categorySource,
    merchantId,
    patternId,
    transferKind,
    linkedTxnId,
    unsure,
    groupId,
    groupRole,
    effectiveAmountPaise,
    effectiveDirection,
    subcategory,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'txn_classification';
  @override
  VerificationContext validateIntegrity(
    Insertable<ClassRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('txn_id')) {
      context.handle(
        _txnIdMeta,
        txnId.isAcceptableOrUnknown(data['txn_id']!, _txnIdMeta),
      );
    }
    if (data.containsKey('ledger_class')) {
      context.handle(
        _ledgerClassMeta,
        ledgerClass.isAcceptableOrUnknown(
          data['ledger_class']!,
          _ledgerClassMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ledgerClassMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('category_source')) {
      context.handle(
        _categorySourceMeta,
        categorySource.isAcceptableOrUnknown(
          data['category_source']!,
          _categorySourceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categorySourceMeta);
    }
    if (data.containsKey('merchant_id')) {
      context.handle(
        _merchantIdMeta,
        merchantId.isAcceptableOrUnknown(data['merchant_id']!, _merchantIdMeta),
      );
    }
    if (data.containsKey('pattern_id')) {
      context.handle(
        _patternIdMeta,
        patternId.isAcceptableOrUnknown(data['pattern_id']!, _patternIdMeta),
      );
    }
    if (data.containsKey('transfer_kind')) {
      context.handle(
        _transferKindMeta,
        transferKind.isAcceptableOrUnknown(
          data['transfer_kind']!,
          _transferKindMeta,
        ),
      );
    }
    if (data.containsKey('linked_txn_id')) {
      context.handle(
        _linkedTxnIdMeta,
        linkedTxnId.isAcceptableOrUnknown(
          data['linked_txn_id']!,
          _linkedTxnIdMeta,
        ),
      );
    }
    if (data.containsKey('unsure')) {
      context.handle(
        _unsureMeta,
        unsure.isAcceptableOrUnknown(data['unsure']!, _unsureMeta),
      );
    } else if (isInserting) {
      context.missing(_unsureMeta);
    }
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    }
    if (data.containsKey('group_role')) {
      context.handle(
        _groupRoleMeta,
        groupRole.isAcceptableOrUnknown(data['group_role']!, _groupRoleMeta),
      );
    }
    if (data.containsKey('effective_amount_paise')) {
      context.handle(
        _effectiveAmountPaiseMeta,
        effectiveAmountPaise.isAcceptableOrUnknown(
          data['effective_amount_paise']!,
          _effectiveAmountPaiseMeta,
        ),
      );
    }
    if (data.containsKey('effective_direction')) {
      context.handle(
        _effectiveDirectionMeta,
        effectiveDirection.isAcceptableOrUnknown(
          data['effective_direction']!,
          _effectiveDirectionMeta,
        ),
      );
    }
    if (data.containsKey('subcategory')) {
      context.handle(
        _subcategoryMeta,
        subcategory.isAcceptableOrUnknown(
          data['subcategory']!,
          _subcategoryMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {txnId};
  @override
  ClassRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ClassRow(
      txnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}txn_id'],
      )!,
      ledgerClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ledger_class'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      categorySource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_source'],
      )!,
      merchantId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}merchant_id'],
      ),
      patternId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern_id'],
      ),
      transferKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transfer_kind'],
      ),
      linkedTxnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}linked_txn_id'],
      ),
      unsure: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}unsure'],
      )!,
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group_id'],
      ),
      groupRole: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_role'],
      ),
      effectiveAmountPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}effective_amount_paise'],
      ),
      effectiveDirection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_direction'],
      ),
      subcategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subcategory'],
      ),
    );
  }

  @override
  $TxnClassificationTable createAlias(String alias) {
    return $TxnClassificationTable(attachedDatabase, alias);
  }
}

class ClassRow extends DataClass implements Insertable<ClassRow> {
  final int txnId;
  final String ledgerClass;
  final String category;
  final String categorySource;
  final String? merchantId;
  final String? patternId;
  final String? transferKind;
  final int? linkedTxnId;
  final bool unsure;

  /// The linked-payment group the row belongs to, while it is suggested or
  /// clubbed.
  final int? groupId;

  /// `anchor` or `member`, only once the group is clubbed.
  final String? groupRole;

  /// The net of a clubbed group, on its anchor row. Null: the row's own
  /// amount counts.
  final int? effectiveAmountPaise;

  /// `Direction.name` of the net; null: the row's own direction.
  final String? effectiveDirection;

  /// The subcategory of [category]; null: none.
  final String? subcategory;
  const ClassRow({
    required this.txnId,
    required this.ledgerClass,
    required this.category,
    required this.categorySource,
    this.merchantId,
    this.patternId,
    this.transferKind,
    this.linkedTxnId,
    required this.unsure,
    this.groupId,
    this.groupRole,
    this.effectiveAmountPaise,
    this.effectiveDirection,
    this.subcategory,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['txn_id'] = Variable<int>(txnId);
    map['ledger_class'] = Variable<String>(ledgerClass);
    map['category'] = Variable<String>(category);
    map['category_source'] = Variable<String>(categorySource);
    if (!nullToAbsent || merchantId != null) {
      map['merchant_id'] = Variable<String>(merchantId);
    }
    if (!nullToAbsent || patternId != null) {
      map['pattern_id'] = Variable<String>(patternId);
    }
    if (!nullToAbsent || transferKind != null) {
      map['transfer_kind'] = Variable<String>(transferKind);
    }
    if (!nullToAbsent || linkedTxnId != null) {
      map['linked_txn_id'] = Variable<int>(linkedTxnId);
    }
    map['unsure'] = Variable<bool>(unsure);
    if (!nullToAbsent || groupId != null) {
      map['group_id'] = Variable<int>(groupId);
    }
    if (!nullToAbsent || groupRole != null) {
      map['group_role'] = Variable<String>(groupRole);
    }
    if (!nullToAbsent || effectiveAmountPaise != null) {
      map['effective_amount_paise'] = Variable<int>(effectiveAmountPaise);
    }
    if (!nullToAbsent || effectiveDirection != null) {
      map['effective_direction'] = Variable<String>(effectiveDirection);
    }
    if (!nullToAbsent || subcategory != null) {
      map['subcategory'] = Variable<String>(subcategory);
    }
    return map;
  }

  TxnClassificationCompanion toCompanion(bool nullToAbsent) {
    return TxnClassificationCompanion(
      txnId: Value(txnId),
      ledgerClass: Value(ledgerClass),
      category: Value(category),
      categorySource: Value(categorySource),
      merchantId: merchantId == null && nullToAbsent
          ? const Value.absent()
          : Value(merchantId),
      patternId: patternId == null && nullToAbsent
          ? const Value.absent()
          : Value(patternId),
      transferKind: transferKind == null && nullToAbsent
          ? const Value.absent()
          : Value(transferKind),
      linkedTxnId: linkedTxnId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedTxnId),
      unsure: Value(unsure),
      groupId: groupId == null && nullToAbsent
          ? const Value.absent()
          : Value(groupId),
      groupRole: groupRole == null && nullToAbsent
          ? const Value.absent()
          : Value(groupRole),
      effectiveAmountPaise: effectiveAmountPaise == null && nullToAbsent
          ? const Value.absent()
          : Value(effectiveAmountPaise),
      effectiveDirection: effectiveDirection == null && nullToAbsent
          ? const Value.absent()
          : Value(effectiveDirection),
      subcategory: subcategory == null && nullToAbsent
          ? const Value.absent()
          : Value(subcategory),
    );
  }

  factory ClassRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ClassRow(
      txnId: serializer.fromJson<int>(json['txnId']),
      ledgerClass: serializer.fromJson<String>(json['ledgerClass']),
      category: serializer.fromJson<String>(json['category']),
      categorySource: serializer.fromJson<String>(json['categorySource']),
      merchantId: serializer.fromJson<String?>(json['merchantId']),
      patternId: serializer.fromJson<String?>(json['patternId']),
      transferKind: serializer.fromJson<String?>(json['transferKind']),
      linkedTxnId: serializer.fromJson<int?>(json['linkedTxnId']),
      unsure: serializer.fromJson<bool>(json['unsure']),
      groupId: serializer.fromJson<int?>(json['groupId']),
      groupRole: serializer.fromJson<String?>(json['groupRole']),
      effectiveAmountPaise: serializer.fromJson<int?>(
        json['effectiveAmountPaise'],
      ),
      effectiveDirection: serializer.fromJson<String?>(
        json['effectiveDirection'],
      ),
      subcategory: serializer.fromJson<String?>(json['subcategory']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'txnId': serializer.toJson<int>(txnId),
      'ledgerClass': serializer.toJson<String>(ledgerClass),
      'category': serializer.toJson<String>(category),
      'categorySource': serializer.toJson<String>(categorySource),
      'merchantId': serializer.toJson<String?>(merchantId),
      'patternId': serializer.toJson<String?>(patternId),
      'transferKind': serializer.toJson<String?>(transferKind),
      'linkedTxnId': serializer.toJson<int?>(linkedTxnId),
      'unsure': serializer.toJson<bool>(unsure),
      'groupId': serializer.toJson<int?>(groupId),
      'groupRole': serializer.toJson<String?>(groupRole),
      'effectiveAmountPaise': serializer.toJson<int?>(effectiveAmountPaise),
      'effectiveDirection': serializer.toJson<String?>(effectiveDirection),
      'subcategory': serializer.toJson<String?>(subcategory),
    };
  }

  ClassRow copyWith({
    int? txnId,
    String? ledgerClass,
    String? category,
    String? categorySource,
    Value<String?> merchantId = const Value.absent(),
    Value<String?> patternId = const Value.absent(),
    Value<String?> transferKind = const Value.absent(),
    Value<int?> linkedTxnId = const Value.absent(),
    bool? unsure,
    Value<int?> groupId = const Value.absent(),
    Value<String?> groupRole = const Value.absent(),
    Value<int?> effectiveAmountPaise = const Value.absent(),
    Value<String?> effectiveDirection = const Value.absent(),
    Value<String?> subcategory = const Value.absent(),
  }) => ClassRow(
    txnId: txnId ?? this.txnId,
    ledgerClass: ledgerClass ?? this.ledgerClass,
    category: category ?? this.category,
    categorySource: categorySource ?? this.categorySource,
    merchantId: merchantId.present ? merchantId.value : this.merchantId,
    patternId: patternId.present ? patternId.value : this.patternId,
    transferKind: transferKind.present ? transferKind.value : this.transferKind,
    linkedTxnId: linkedTxnId.present ? linkedTxnId.value : this.linkedTxnId,
    unsure: unsure ?? this.unsure,
    groupId: groupId.present ? groupId.value : this.groupId,
    groupRole: groupRole.present ? groupRole.value : this.groupRole,
    effectiveAmountPaise: effectiveAmountPaise.present
        ? effectiveAmountPaise.value
        : this.effectiveAmountPaise,
    effectiveDirection: effectiveDirection.present
        ? effectiveDirection.value
        : this.effectiveDirection,
    subcategory: subcategory.present ? subcategory.value : this.subcategory,
  );
  ClassRow copyWithCompanion(TxnClassificationCompanion data) {
    return ClassRow(
      txnId: data.txnId.present ? data.txnId.value : this.txnId,
      ledgerClass: data.ledgerClass.present
          ? data.ledgerClass.value
          : this.ledgerClass,
      category: data.category.present ? data.category.value : this.category,
      categorySource: data.categorySource.present
          ? data.categorySource.value
          : this.categorySource,
      merchantId: data.merchantId.present
          ? data.merchantId.value
          : this.merchantId,
      patternId: data.patternId.present ? data.patternId.value : this.patternId,
      transferKind: data.transferKind.present
          ? data.transferKind.value
          : this.transferKind,
      linkedTxnId: data.linkedTxnId.present
          ? data.linkedTxnId.value
          : this.linkedTxnId,
      unsure: data.unsure.present ? data.unsure.value : this.unsure,
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      groupRole: data.groupRole.present ? data.groupRole.value : this.groupRole,
      effectiveAmountPaise: data.effectiveAmountPaise.present
          ? data.effectiveAmountPaise.value
          : this.effectiveAmountPaise,
      effectiveDirection: data.effectiveDirection.present
          ? data.effectiveDirection.value
          : this.effectiveDirection,
      subcategory: data.subcategory.present
          ? data.subcategory.value
          : this.subcategory,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ClassRow(')
          ..write('txnId: $txnId, ')
          ..write('ledgerClass: $ledgerClass, ')
          ..write('category: $category, ')
          ..write('categorySource: $categorySource, ')
          ..write('merchantId: $merchantId, ')
          ..write('patternId: $patternId, ')
          ..write('transferKind: $transferKind, ')
          ..write('linkedTxnId: $linkedTxnId, ')
          ..write('unsure: $unsure, ')
          ..write('groupId: $groupId, ')
          ..write('groupRole: $groupRole, ')
          ..write('effectiveAmountPaise: $effectiveAmountPaise, ')
          ..write('effectiveDirection: $effectiveDirection, ')
          ..write('subcategory: $subcategory')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    txnId,
    ledgerClass,
    category,
    categorySource,
    merchantId,
    patternId,
    transferKind,
    linkedTxnId,
    unsure,
    groupId,
    groupRole,
    effectiveAmountPaise,
    effectiveDirection,
    subcategory,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ClassRow &&
          other.txnId == this.txnId &&
          other.ledgerClass == this.ledgerClass &&
          other.category == this.category &&
          other.categorySource == this.categorySource &&
          other.merchantId == this.merchantId &&
          other.patternId == this.patternId &&
          other.transferKind == this.transferKind &&
          other.linkedTxnId == this.linkedTxnId &&
          other.unsure == this.unsure &&
          other.groupId == this.groupId &&
          other.groupRole == this.groupRole &&
          other.effectiveAmountPaise == this.effectiveAmountPaise &&
          other.effectiveDirection == this.effectiveDirection &&
          other.subcategory == this.subcategory);
}

class TxnClassificationCompanion extends UpdateCompanion<ClassRow> {
  final Value<int> txnId;
  final Value<String> ledgerClass;
  final Value<String> category;
  final Value<String> categorySource;
  final Value<String?> merchantId;
  final Value<String?> patternId;
  final Value<String?> transferKind;
  final Value<int?> linkedTxnId;
  final Value<bool> unsure;
  final Value<int?> groupId;
  final Value<String?> groupRole;
  final Value<int?> effectiveAmountPaise;
  final Value<String?> effectiveDirection;
  final Value<String?> subcategory;
  const TxnClassificationCompanion({
    this.txnId = const Value.absent(),
    this.ledgerClass = const Value.absent(),
    this.category = const Value.absent(),
    this.categorySource = const Value.absent(),
    this.merchantId = const Value.absent(),
    this.patternId = const Value.absent(),
    this.transferKind = const Value.absent(),
    this.linkedTxnId = const Value.absent(),
    this.unsure = const Value.absent(),
    this.groupId = const Value.absent(),
    this.groupRole = const Value.absent(),
    this.effectiveAmountPaise = const Value.absent(),
    this.effectiveDirection = const Value.absent(),
    this.subcategory = const Value.absent(),
  });
  TxnClassificationCompanion.insert({
    this.txnId = const Value.absent(),
    required String ledgerClass,
    required String category,
    required String categorySource,
    this.merchantId = const Value.absent(),
    this.patternId = const Value.absent(),
    this.transferKind = const Value.absent(),
    this.linkedTxnId = const Value.absent(),
    required bool unsure,
    this.groupId = const Value.absent(),
    this.groupRole = const Value.absent(),
    this.effectiveAmountPaise = const Value.absent(),
    this.effectiveDirection = const Value.absent(),
    this.subcategory = const Value.absent(),
  }) : ledgerClass = Value(ledgerClass),
       category = Value(category),
       categorySource = Value(categorySource),
       unsure = Value(unsure);
  static Insertable<ClassRow> custom({
    Expression<int>? txnId,
    Expression<String>? ledgerClass,
    Expression<String>? category,
    Expression<String>? categorySource,
    Expression<String>? merchantId,
    Expression<String>? patternId,
    Expression<String>? transferKind,
    Expression<int>? linkedTxnId,
    Expression<bool>? unsure,
    Expression<int>? groupId,
    Expression<String>? groupRole,
    Expression<int>? effectiveAmountPaise,
    Expression<String>? effectiveDirection,
    Expression<String>? subcategory,
  }) {
    return RawValuesInsertable({
      if (txnId != null) 'txn_id': txnId,
      if (ledgerClass != null) 'ledger_class': ledgerClass,
      if (category != null) 'category': category,
      if (categorySource != null) 'category_source': categorySource,
      if (merchantId != null) 'merchant_id': merchantId,
      if (patternId != null) 'pattern_id': patternId,
      if (transferKind != null) 'transfer_kind': transferKind,
      if (linkedTxnId != null) 'linked_txn_id': linkedTxnId,
      if (unsure != null) 'unsure': unsure,
      if (groupId != null) 'group_id': groupId,
      if (groupRole != null) 'group_role': groupRole,
      if (effectiveAmountPaise != null)
        'effective_amount_paise': effectiveAmountPaise,
      if (effectiveDirection != null) 'effective_direction': effectiveDirection,
      if (subcategory != null) 'subcategory': subcategory,
    });
  }

  TxnClassificationCompanion copyWith({
    Value<int>? txnId,
    Value<String>? ledgerClass,
    Value<String>? category,
    Value<String>? categorySource,
    Value<String?>? merchantId,
    Value<String?>? patternId,
    Value<String?>? transferKind,
    Value<int?>? linkedTxnId,
    Value<bool>? unsure,
    Value<int?>? groupId,
    Value<String?>? groupRole,
    Value<int?>? effectiveAmountPaise,
    Value<String?>? effectiveDirection,
    Value<String?>? subcategory,
  }) {
    return TxnClassificationCompanion(
      txnId: txnId ?? this.txnId,
      ledgerClass: ledgerClass ?? this.ledgerClass,
      category: category ?? this.category,
      categorySource: categorySource ?? this.categorySource,
      merchantId: merchantId ?? this.merchantId,
      patternId: patternId ?? this.patternId,
      transferKind: transferKind ?? this.transferKind,
      linkedTxnId: linkedTxnId ?? this.linkedTxnId,
      unsure: unsure ?? this.unsure,
      groupId: groupId ?? this.groupId,
      groupRole: groupRole ?? this.groupRole,
      effectiveAmountPaise: effectiveAmountPaise ?? this.effectiveAmountPaise,
      effectiveDirection: effectiveDirection ?? this.effectiveDirection,
      subcategory: subcategory ?? this.subcategory,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (txnId.present) {
      map['txn_id'] = Variable<int>(txnId.value);
    }
    if (ledgerClass.present) {
      map['ledger_class'] = Variable<String>(ledgerClass.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (categorySource.present) {
      map['category_source'] = Variable<String>(categorySource.value);
    }
    if (merchantId.present) {
      map['merchant_id'] = Variable<String>(merchantId.value);
    }
    if (patternId.present) {
      map['pattern_id'] = Variable<String>(patternId.value);
    }
    if (transferKind.present) {
      map['transfer_kind'] = Variable<String>(transferKind.value);
    }
    if (linkedTxnId.present) {
      map['linked_txn_id'] = Variable<int>(linkedTxnId.value);
    }
    if (unsure.present) {
      map['unsure'] = Variable<bool>(unsure.value);
    }
    if (groupId.present) {
      map['group_id'] = Variable<int>(groupId.value);
    }
    if (groupRole.present) {
      map['group_role'] = Variable<String>(groupRole.value);
    }
    if (effectiveAmountPaise.present) {
      map['effective_amount_paise'] = Variable<int>(effectiveAmountPaise.value);
    }
    if (effectiveDirection.present) {
      map['effective_direction'] = Variable<String>(effectiveDirection.value);
    }
    if (subcategory.present) {
      map['subcategory'] = Variable<String>(subcategory.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TxnClassificationCompanion(')
          ..write('txnId: $txnId, ')
          ..write('ledgerClass: $ledgerClass, ')
          ..write('category: $category, ')
          ..write('categorySource: $categorySource, ')
          ..write('merchantId: $merchantId, ')
          ..write('patternId: $patternId, ')
          ..write('transferKind: $transferKind, ')
          ..write('linkedTxnId: $linkedTxnId, ')
          ..write('unsure: $unsure, ')
          ..write('groupId: $groupId, ')
          ..write('groupRole: $groupRole, ')
          ..write('effectiveAmountPaise: $effectiveAmountPaise, ')
          ..write('effectiveDirection: $effectiveDirection, ')
          ..write('subcategory: $subcategory')
          ..write(')'))
        .toString();
  }
}

class $UserDecisionsTable extends UserDecisions
    with TableInfo<$UserDecisionsTable, DecisionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserDecisionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _txnIdMeta = const VerificationMeta('txnId');
  @override
  late final GeneratedColumn<int> txnId = GeneratedColumn<int>(
    'txn_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _decidedAtMeta = const VerificationMeta(
    'decidedAt',
  );
  @override
  late final GeneratedColumn<DateTime> decidedAt = GeneratedColumn<DateTime>(
    'decided_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subcategoryMeta = const VerificationMeta(
    'subcategory',
  );
  @override
  late final GeneratedColumn<String> subcategory = GeneratedColumn<String>(
    'subcategory',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    txnId,
    kind,
    value,
    decidedAt,
    subcategory,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_decisions';
  @override
  VerificationContext validateIntegrity(
    Insertable<DecisionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('txn_id')) {
      context.handle(
        _txnIdMeta,
        txnId.isAcceptableOrUnknown(data['txn_id']!, _txnIdMeta),
      );
    } else if (isInserting) {
      context.missing(_txnIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('decided_at')) {
      context.handle(
        _decidedAtMeta,
        decidedAt.isAcceptableOrUnknown(data['decided_at']!, _decidedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_decidedAtMeta);
    }
    if (data.containsKey('subcategory')) {
      context.handle(
        _subcategoryMeta,
        subcategory.isAcceptableOrUnknown(
          data['subcategory']!,
          _subcategoryMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {txnId, kind};
  @override
  DecisionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DecisionRow(
      txnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}txn_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      decidedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}decided_at'],
      )!,
      subcategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subcategory'],
      ),
    );
  }

  @override
  $UserDecisionsTable createAlias(String alias) {
    return $UserDecisionsTable(attachedDatabase, alias);
  }
}

class DecisionRow extends DataClass implements Insertable<DecisionRow> {
  final int txnId;
  final String kind;
  final String value;
  final DateTime decidedAt;

  /// On a `category` decision, the subcategory of [value]; null: none.
  final String? subcategory;
  const DecisionRow({
    required this.txnId,
    required this.kind,
    required this.value,
    required this.decidedAt,
    this.subcategory,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['txn_id'] = Variable<int>(txnId);
    map['kind'] = Variable<String>(kind);
    map['value'] = Variable<String>(value);
    map['decided_at'] = Variable<DateTime>(decidedAt);
    if (!nullToAbsent || subcategory != null) {
      map['subcategory'] = Variable<String>(subcategory);
    }
    return map;
  }

  UserDecisionsCompanion toCompanion(bool nullToAbsent) {
    return UserDecisionsCompanion(
      txnId: Value(txnId),
      kind: Value(kind),
      value: Value(value),
      decidedAt: Value(decidedAt),
      subcategory: subcategory == null && nullToAbsent
          ? const Value.absent()
          : Value(subcategory),
    );
  }

  factory DecisionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DecisionRow(
      txnId: serializer.fromJson<int>(json['txnId']),
      kind: serializer.fromJson<String>(json['kind']),
      value: serializer.fromJson<String>(json['value']),
      decidedAt: serializer.fromJson<DateTime>(json['decidedAt']),
      subcategory: serializer.fromJson<String?>(json['subcategory']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'txnId': serializer.toJson<int>(txnId),
      'kind': serializer.toJson<String>(kind),
      'value': serializer.toJson<String>(value),
      'decidedAt': serializer.toJson<DateTime>(decidedAt),
      'subcategory': serializer.toJson<String?>(subcategory),
    };
  }

  DecisionRow copyWith({
    int? txnId,
    String? kind,
    String? value,
    DateTime? decidedAt,
    Value<String?> subcategory = const Value.absent(),
  }) => DecisionRow(
    txnId: txnId ?? this.txnId,
    kind: kind ?? this.kind,
    value: value ?? this.value,
    decidedAt: decidedAt ?? this.decidedAt,
    subcategory: subcategory.present ? subcategory.value : this.subcategory,
  );
  DecisionRow copyWithCompanion(UserDecisionsCompanion data) {
    return DecisionRow(
      txnId: data.txnId.present ? data.txnId.value : this.txnId,
      kind: data.kind.present ? data.kind.value : this.kind,
      value: data.value.present ? data.value.value : this.value,
      decidedAt: data.decidedAt.present ? data.decidedAt.value : this.decidedAt,
      subcategory: data.subcategory.present
          ? data.subcategory.value
          : this.subcategory,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DecisionRow(')
          ..write('txnId: $txnId, ')
          ..write('kind: $kind, ')
          ..write('value: $value, ')
          ..write('decidedAt: $decidedAt, ')
          ..write('subcategory: $subcategory')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(txnId, kind, value, decidedAt, subcategory);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DecisionRow &&
          other.txnId == this.txnId &&
          other.kind == this.kind &&
          other.value == this.value &&
          other.decidedAt == this.decidedAt &&
          other.subcategory == this.subcategory);
}

class UserDecisionsCompanion extends UpdateCompanion<DecisionRow> {
  final Value<int> txnId;
  final Value<String> kind;
  final Value<String> value;
  final Value<DateTime> decidedAt;
  final Value<String?> subcategory;
  final Value<int> rowid;
  const UserDecisionsCompanion({
    this.txnId = const Value.absent(),
    this.kind = const Value.absent(),
    this.value = const Value.absent(),
    this.decidedAt = const Value.absent(),
    this.subcategory = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserDecisionsCompanion.insert({
    required int txnId,
    required String kind,
    required String value,
    required DateTime decidedAt,
    this.subcategory = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : txnId = Value(txnId),
       kind = Value(kind),
       value = Value(value),
       decidedAt = Value(decidedAt);
  static Insertable<DecisionRow> custom({
    Expression<int>? txnId,
    Expression<String>? kind,
    Expression<String>? value,
    Expression<DateTime>? decidedAt,
    Expression<String>? subcategory,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (txnId != null) 'txn_id': txnId,
      if (kind != null) 'kind': kind,
      if (value != null) 'value': value,
      if (decidedAt != null) 'decided_at': decidedAt,
      if (subcategory != null) 'subcategory': subcategory,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserDecisionsCompanion copyWith({
    Value<int>? txnId,
    Value<String>? kind,
    Value<String>? value,
    Value<DateTime>? decidedAt,
    Value<String?>? subcategory,
    Value<int>? rowid,
  }) {
    return UserDecisionsCompanion(
      txnId: txnId ?? this.txnId,
      kind: kind ?? this.kind,
      value: value ?? this.value,
      decidedAt: decidedAt ?? this.decidedAt,
      subcategory: subcategory ?? this.subcategory,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (txnId.present) {
      map['txn_id'] = Variable<int>(txnId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (decidedAt.present) {
      map['decided_at'] = Variable<DateTime>(decidedAt.value);
    }
    if (subcategory.present) {
      map['subcategory'] = Variable<String>(subcategory.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserDecisionsCompanion(')
          ..write('txnId: $txnId, ')
          ..write('kind: $kind, ')
          ..write('value: $value, ')
          ..write('decidedAt: $decidedAt, ')
          ..write('subcategory: $subcategory, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PatternCandidatesTable extends PatternCandidates
    with TableInfo<$PatternCandidatesTable, PatternRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PatternCandidatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ruleJsonMeta = const VerificationMeta(
    'ruleJson',
  );
  @override
  late final GeneratedColumn<String> ruleJson = GeneratedColumn<String>(
    'rule_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _evidenceMeta = const VerificationMeta(
    'evidence',
  );
  @override
  late final GeneratedColumn<int> evidence = GeneratedColumn<int>(
    'evidence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _factsJsonMeta = const VerificationMeta(
    'factsJson',
  );
  @override
  late final GeneratedColumn<String> factsJson = GeneratedColumn<String>(
    'facts_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dismissedAtMeta = const VerificationMeta(
    'dismissedAt',
  );
  @override
  late final GeneratedColumn<DateTime> dismissedAt = GeneratedColumn<DateTime>(
    'dismissed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dismissedEvidenceMeta = const VerificationMeta(
    'dismissedEvidence',
  );
  @override
  late final GeneratedColumn<int> dismissedEvidence = GeneratedColumn<int>(
    'dismissed_evidence',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    ruleJson,
    category,
    status,
    evidence,
    factsJson,
    dismissedAt,
    dismissedEvidence,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pattern_candidates';
  @override
  VerificationContext validateIntegrity(
    Insertable<PatternRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('rule_json')) {
      context.handle(
        _ruleJsonMeta,
        ruleJson.isAcceptableOrUnknown(data['rule_json']!, _ruleJsonMeta),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('evidence')) {
      context.handle(
        _evidenceMeta,
        evidence.isAcceptableOrUnknown(data['evidence']!, _evidenceMeta),
      );
    } else if (isInserting) {
      context.missing(_evidenceMeta);
    }
    if (data.containsKey('facts_json')) {
      context.handle(
        _factsJsonMeta,
        factsJson.isAcceptableOrUnknown(data['facts_json']!, _factsJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_factsJsonMeta);
    }
    if (data.containsKey('dismissed_at')) {
      context.handle(
        _dismissedAtMeta,
        dismissedAt.isAcceptableOrUnknown(
          data['dismissed_at']!,
          _dismissedAtMeta,
        ),
      );
    }
    if (data.containsKey('dismissed_evidence')) {
      context.handle(
        _dismissedEvidenceMeta,
        dismissedEvidence.isAcceptableOrUnknown(
          data['dismissed_evidence']!,
          _dismissedEvidenceMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PatternRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PatternRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      ruleJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_json'],
      ),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      evidence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}evidence'],
      )!,
      factsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}facts_json'],
      )!,
      dismissedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}dismissed_at'],
      ),
      dismissedEvidence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dismissed_evidence'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PatternCandidatesTable createAlias(String alias) {
    return $PatternCandidatesTable(attachedDatabase, alias);
  }
}

class PatternRow extends DataClass implements Insertable<PatternRow> {
  final String id;
  final String kind;
  final String? ruleJson;
  final String? category;
  final String status;
  final int evidence;
  final String factsJson;
  final DateTime? dismissedAt;
  final int? dismissedEvidence;
  final DateTime updatedAt;
  const PatternRow({
    required this.id,
    required this.kind,
    this.ruleJson,
    this.category,
    required this.status,
    required this.evidence,
    required this.factsJson,
    this.dismissedAt,
    this.dismissedEvidence,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || ruleJson != null) {
      map['rule_json'] = Variable<String>(ruleJson);
    }
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    map['status'] = Variable<String>(status);
    map['evidence'] = Variable<int>(evidence);
    map['facts_json'] = Variable<String>(factsJson);
    if (!nullToAbsent || dismissedAt != null) {
      map['dismissed_at'] = Variable<DateTime>(dismissedAt);
    }
    if (!nullToAbsent || dismissedEvidence != null) {
      map['dismissed_evidence'] = Variable<int>(dismissedEvidence);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PatternCandidatesCompanion toCompanion(bool nullToAbsent) {
    return PatternCandidatesCompanion(
      id: Value(id),
      kind: Value(kind),
      ruleJson: ruleJson == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleJson),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      status: Value(status),
      evidence: Value(evidence),
      factsJson: Value(factsJson),
      dismissedAt: dismissedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(dismissedAt),
      dismissedEvidence: dismissedEvidence == null && nullToAbsent
          ? const Value.absent()
          : Value(dismissedEvidence),
      updatedAt: Value(updatedAt),
    );
  }

  factory PatternRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PatternRow(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      ruleJson: serializer.fromJson<String?>(json['ruleJson']),
      category: serializer.fromJson<String?>(json['category']),
      status: serializer.fromJson<String>(json['status']),
      evidence: serializer.fromJson<int>(json['evidence']),
      factsJson: serializer.fromJson<String>(json['factsJson']),
      dismissedAt: serializer.fromJson<DateTime?>(json['dismissedAt']),
      dismissedEvidence: serializer.fromJson<int?>(json['dismissedEvidence']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'ruleJson': serializer.toJson<String?>(ruleJson),
      'category': serializer.toJson<String?>(category),
      'status': serializer.toJson<String>(status),
      'evidence': serializer.toJson<int>(evidence),
      'factsJson': serializer.toJson<String>(factsJson),
      'dismissedAt': serializer.toJson<DateTime?>(dismissedAt),
      'dismissedEvidence': serializer.toJson<int?>(dismissedEvidence),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PatternRow copyWith({
    String? id,
    String? kind,
    Value<String?> ruleJson = const Value.absent(),
    Value<String?> category = const Value.absent(),
    String? status,
    int? evidence,
    String? factsJson,
    Value<DateTime?> dismissedAt = const Value.absent(),
    Value<int?> dismissedEvidence = const Value.absent(),
    DateTime? updatedAt,
  }) => PatternRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    ruleJson: ruleJson.present ? ruleJson.value : this.ruleJson,
    category: category.present ? category.value : this.category,
    status: status ?? this.status,
    evidence: evidence ?? this.evidence,
    factsJson: factsJson ?? this.factsJson,
    dismissedAt: dismissedAt.present ? dismissedAt.value : this.dismissedAt,
    dismissedEvidence: dismissedEvidence.present
        ? dismissedEvidence.value
        : this.dismissedEvidence,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PatternRow copyWithCompanion(PatternCandidatesCompanion data) {
    return PatternRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      ruleJson: data.ruleJson.present ? data.ruleJson.value : this.ruleJson,
      category: data.category.present ? data.category.value : this.category,
      status: data.status.present ? data.status.value : this.status,
      evidence: data.evidence.present ? data.evidence.value : this.evidence,
      factsJson: data.factsJson.present ? data.factsJson.value : this.factsJson,
      dismissedAt: data.dismissedAt.present
          ? data.dismissedAt.value
          : this.dismissedAt,
      dismissedEvidence: data.dismissedEvidence.present
          ? data.dismissedEvidence.value
          : this.dismissedEvidence,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PatternRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('ruleJson: $ruleJson, ')
          ..write('category: $category, ')
          ..write('status: $status, ')
          ..write('evidence: $evidence, ')
          ..write('factsJson: $factsJson, ')
          ..write('dismissedAt: $dismissedAt, ')
          ..write('dismissedEvidence: $dismissedEvidence, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    ruleJson,
    category,
    status,
    evidence,
    factsJson,
    dismissedAt,
    dismissedEvidence,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PatternRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.ruleJson == this.ruleJson &&
          other.category == this.category &&
          other.status == this.status &&
          other.evidence == this.evidence &&
          other.factsJson == this.factsJson &&
          other.dismissedAt == this.dismissedAt &&
          other.dismissedEvidence == this.dismissedEvidence &&
          other.updatedAt == this.updatedAt);
}

class PatternCandidatesCompanion extends UpdateCompanion<PatternRow> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String?> ruleJson;
  final Value<String?> category;
  final Value<String> status;
  final Value<int> evidence;
  final Value<String> factsJson;
  final Value<DateTime?> dismissedAt;
  final Value<int?> dismissedEvidence;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PatternCandidatesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.ruleJson = const Value.absent(),
    this.category = const Value.absent(),
    this.status = const Value.absent(),
    this.evidence = const Value.absent(),
    this.factsJson = const Value.absent(),
    this.dismissedAt = const Value.absent(),
    this.dismissedEvidence = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PatternCandidatesCompanion.insert({
    required String id,
    required String kind,
    this.ruleJson = const Value.absent(),
    this.category = const Value.absent(),
    required String status,
    required int evidence,
    required String factsJson,
    this.dismissedAt = const Value.absent(),
    this.dismissedEvidence = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       status = Value(status),
       evidence = Value(evidence),
       factsJson = Value(factsJson),
       updatedAt = Value(updatedAt);
  static Insertable<PatternRow> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? ruleJson,
    Expression<String>? category,
    Expression<String>? status,
    Expression<int>? evidence,
    Expression<String>? factsJson,
    Expression<DateTime>? dismissedAt,
    Expression<int>? dismissedEvidence,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (ruleJson != null) 'rule_json': ruleJson,
      if (category != null) 'category': category,
      if (status != null) 'status': status,
      if (evidence != null) 'evidence': evidence,
      if (factsJson != null) 'facts_json': factsJson,
      if (dismissedAt != null) 'dismissed_at': dismissedAt,
      if (dismissedEvidence != null) 'dismissed_evidence': dismissedEvidence,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PatternCandidatesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String?>? ruleJson,
    Value<String?>? category,
    Value<String>? status,
    Value<int>? evidence,
    Value<String>? factsJson,
    Value<DateTime?>? dismissedAt,
    Value<int?>? dismissedEvidence,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PatternCandidatesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      ruleJson: ruleJson ?? this.ruleJson,
      category: category ?? this.category,
      status: status ?? this.status,
      evidence: evidence ?? this.evidence,
      factsJson: factsJson ?? this.factsJson,
      dismissedAt: dismissedAt ?? this.dismissedAt,
      dismissedEvidence: dismissedEvidence ?? this.dismissedEvidence,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (ruleJson.present) {
      map['rule_json'] = Variable<String>(ruleJson.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (evidence.present) {
      map['evidence'] = Variable<int>(evidence.value);
    }
    if (factsJson.present) {
      map['facts_json'] = Variable<String>(factsJson.value);
    }
    if (dismissedAt.present) {
      map['dismissed_at'] = Variable<DateTime>(dismissedAt.value);
    }
    if (dismissedEvidence.present) {
      map['dismissed_evidence'] = Variable<int>(dismissedEvidence.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PatternCandidatesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('ruleJson: $ruleJson, ')
          ..write('category: $category, ')
          ..write('status: $status, ')
          ..write('evidence: $evidence, ')
          ..write('factsJson: $factsJson, ')
          ..write('dismissedAt: $dismissedAt, ')
          ..write('dismissedEvidence: $dismissedEvidence, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScanIntentsTable extends ScanIntents
    with TableInfo<$ScanIntentsTable, ScanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScanIntentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _paMeta = const VerificationMeta('pa');
  @override
  late final GeneratedColumn<String> pa = GeneratedColumn<String>(
    'pa',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pnMeta = const VerificationMeta('pn');
  @override
  late final GeneratedColumn<String> pn = GeneratedColumn<String>(
    'pn',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mcMeta = const VerificationMeta('mc');
  @override
  late final GeneratedColumn<String> mc = GeneratedColumn<String>(
    'mc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _amountPaiseMeta = const VerificationMeta(
    'amountPaise',
  );
  @override
  late final GeneratedColumn<int> amountPaise = GeneratedColumn<int>(
    'amount_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scannedAtMeta = const VerificationMeta(
    'scannedAt',
  );
  @override
  late final GeneratedColumn<DateTime> scannedAt = GeneratedColumn<DateTime>(
    'scanned_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _matchedTxnIdMeta = const VerificationMeta(
    'matchedTxnId',
  );
  @override
  late final GeneratedColumn<int> matchedTxnId = GeneratedColumn<int>(
    'matched_txn_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pa,
    pn,
    mc,
    amountPaise,
    scannedAt,
    matchedTxnId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scan_intents';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('pa')) {
      context.handle(_paMeta, pa.isAcceptableOrUnknown(data['pa']!, _paMeta));
    } else if (isInserting) {
      context.missing(_paMeta);
    }
    if (data.containsKey('pn')) {
      context.handle(_pnMeta, pn.isAcceptableOrUnknown(data['pn']!, _pnMeta));
    }
    if (data.containsKey('mc')) {
      context.handle(_mcMeta, mc.isAcceptableOrUnknown(data['mc']!, _mcMeta));
    }
    if (data.containsKey('amount_paise')) {
      context.handle(
        _amountPaiseMeta,
        amountPaise.isAcceptableOrUnknown(
          data['amount_paise']!,
          _amountPaiseMeta,
        ),
      );
    }
    if (data.containsKey('scanned_at')) {
      context.handle(
        _scannedAtMeta,
        scannedAt.isAcceptableOrUnknown(data['scanned_at']!, _scannedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_scannedAtMeta);
    }
    if (data.containsKey('matched_txn_id')) {
      context.handle(
        _matchedTxnIdMeta,
        matchedTxnId.isAcceptableOrUnknown(
          data['matched_txn_id']!,
          _matchedTxnIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScanRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      pa: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pa'],
      )!,
      pn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pn'],
      ),
      mc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mc'],
      ),
      amountPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paise'],
      ),
      scannedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scanned_at'],
      )!,
      matchedTxnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}matched_txn_id'],
      ),
    );
  }

  @override
  $ScanIntentsTable createAlias(String alias) {
    return $ScanIntentsTable(attachedDatabase, alias);
  }
}

class ScanRow extends DataClass implements Insertable<ScanRow> {
  final int id;

  /// The payee's UPI ID.
  final String pa;
  final String? pn;
  final String? mc;
  final int? amountPaise;
  final DateTime scannedAt;
  final int? matchedTxnId;
  const ScanRow({
    required this.id,
    required this.pa,
    this.pn,
    this.mc,
    this.amountPaise,
    required this.scannedAt,
    this.matchedTxnId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['pa'] = Variable<String>(pa);
    if (!nullToAbsent || pn != null) {
      map['pn'] = Variable<String>(pn);
    }
    if (!nullToAbsent || mc != null) {
      map['mc'] = Variable<String>(mc);
    }
    if (!nullToAbsent || amountPaise != null) {
      map['amount_paise'] = Variable<int>(amountPaise);
    }
    map['scanned_at'] = Variable<DateTime>(scannedAt);
    if (!nullToAbsent || matchedTxnId != null) {
      map['matched_txn_id'] = Variable<int>(matchedTxnId);
    }
    return map;
  }

  ScanIntentsCompanion toCompanion(bool nullToAbsent) {
    return ScanIntentsCompanion(
      id: Value(id),
      pa: Value(pa),
      pn: pn == null && nullToAbsent ? const Value.absent() : Value(pn),
      mc: mc == null && nullToAbsent ? const Value.absent() : Value(mc),
      amountPaise: amountPaise == null && nullToAbsent
          ? const Value.absent()
          : Value(amountPaise),
      scannedAt: Value(scannedAt),
      matchedTxnId: matchedTxnId == null && nullToAbsent
          ? const Value.absent()
          : Value(matchedTxnId),
    );
  }

  factory ScanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScanRow(
      id: serializer.fromJson<int>(json['id']),
      pa: serializer.fromJson<String>(json['pa']),
      pn: serializer.fromJson<String?>(json['pn']),
      mc: serializer.fromJson<String?>(json['mc']),
      amountPaise: serializer.fromJson<int?>(json['amountPaise']),
      scannedAt: serializer.fromJson<DateTime>(json['scannedAt']),
      matchedTxnId: serializer.fromJson<int?>(json['matchedTxnId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'pa': serializer.toJson<String>(pa),
      'pn': serializer.toJson<String?>(pn),
      'mc': serializer.toJson<String?>(mc),
      'amountPaise': serializer.toJson<int?>(amountPaise),
      'scannedAt': serializer.toJson<DateTime>(scannedAt),
      'matchedTxnId': serializer.toJson<int?>(matchedTxnId),
    };
  }

  ScanRow copyWith({
    int? id,
    String? pa,
    Value<String?> pn = const Value.absent(),
    Value<String?> mc = const Value.absent(),
    Value<int?> amountPaise = const Value.absent(),
    DateTime? scannedAt,
    Value<int?> matchedTxnId = const Value.absent(),
  }) => ScanRow(
    id: id ?? this.id,
    pa: pa ?? this.pa,
    pn: pn.present ? pn.value : this.pn,
    mc: mc.present ? mc.value : this.mc,
    amountPaise: amountPaise.present ? amountPaise.value : this.amountPaise,
    scannedAt: scannedAt ?? this.scannedAt,
    matchedTxnId: matchedTxnId.present ? matchedTxnId.value : this.matchedTxnId,
  );
  ScanRow copyWithCompanion(ScanIntentsCompanion data) {
    return ScanRow(
      id: data.id.present ? data.id.value : this.id,
      pa: data.pa.present ? data.pa.value : this.pa,
      pn: data.pn.present ? data.pn.value : this.pn,
      mc: data.mc.present ? data.mc.value : this.mc,
      amountPaise: data.amountPaise.present
          ? data.amountPaise.value
          : this.amountPaise,
      scannedAt: data.scannedAt.present ? data.scannedAt.value : this.scannedAt,
      matchedTxnId: data.matchedTxnId.present
          ? data.matchedTxnId.value
          : this.matchedTxnId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScanRow(')
          ..write('id: $id, ')
          ..write('pa: $pa, ')
          ..write('pn: $pn, ')
          ..write('mc: $mc, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('scannedAt: $scannedAt, ')
          ..write('matchedTxnId: $matchedTxnId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, pa, pn, mc, amountPaise, scannedAt, matchedTxnId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScanRow &&
          other.id == this.id &&
          other.pa == this.pa &&
          other.pn == this.pn &&
          other.mc == this.mc &&
          other.amountPaise == this.amountPaise &&
          other.scannedAt == this.scannedAt &&
          other.matchedTxnId == this.matchedTxnId);
}

class ScanIntentsCompanion extends UpdateCompanion<ScanRow> {
  final Value<int> id;
  final Value<String> pa;
  final Value<String?> pn;
  final Value<String?> mc;
  final Value<int?> amountPaise;
  final Value<DateTime> scannedAt;
  final Value<int?> matchedTxnId;
  const ScanIntentsCompanion({
    this.id = const Value.absent(),
    this.pa = const Value.absent(),
    this.pn = const Value.absent(),
    this.mc = const Value.absent(),
    this.amountPaise = const Value.absent(),
    this.scannedAt = const Value.absent(),
    this.matchedTxnId = const Value.absent(),
  });
  ScanIntentsCompanion.insert({
    this.id = const Value.absent(),
    required String pa,
    this.pn = const Value.absent(),
    this.mc = const Value.absent(),
    this.amountPaise = const Value.absent(),
    required DateTime scannedAt,
    this.matchedTxnId = const Value.absent(),
  }) : pa = Value(pa),
       scannedAt = Value(scannedAt);
  static Insertable<ScanRow> custom({
    Expression<int>? id,
    Expression<String>? pa,
    Expression<String>? pn,
    Expression<String>? mc,
    Expression<int>? amountPaise,
    Expression<DateTime>? scannedAt,
    Expression<int>? matchedTxnId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pa != null) 'pa': pa,
      if (pn != null) 'pn': pn,
      if (mc != null) 'mc': mc,
      if (amountPaise != null) 'amount_paise': amountPaise,
      if (scannedAt != null) 'scanned_at': scannedAt,
      if (matchedTxnId != null) 'matched_txn_id': matchedTxnId,
    });
  }

  ScanIntentsCompanion copyWith({
    Value<int>? id,
    Value<String>? pa,
    Value<String?>? pn,
    Value<String?>? mc,
    Value<int?>? amountPaise,
    Value<DateTime>? scannedAt,
    Value<int?>? matchedTxnId,
  }) {
    return ScanIntentsCompanion(
      id: id ?? this.id,
      pa: pa ?? this.pa,
      pn: pn ?? this.pn,
      mc: mc ?? this.mc,
      amountPaise: amountPaise ?? this.amountPaise,
      scannedAt: scannedAt ?? this.scannedAt,
      matchedTxnId: matchedTxnId ?? this.matchedTxnId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (pa.present) {
      map['pa'] = Variable<String>(pa.value);
    }
    if (pn.present) {
      map['pn'] = Variable<String>(pn.value);
    }
    if (mc.present) {
      map['mc'] = Variable<String>(mc.value);
    }
    if (amountPaise.present) {
      map['amount_paise'] = Variable<int>(amountPaise.value);
    }
    if (scannedAt.present) {
      map['scanned_at'] = Variable<DateTime>(scannedAt.value);
    }
    if (matchedTxnId.present) {
      map['matched_txn_id'] = Variable<int>(matchedTxnId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScanIntentsCompanion(')
          ..write('id: $id, ')
          ..write('pa: $pa, ')
          ..write('pn: $pn, ')
          ..write('mc: $mc, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('scannedAt: $scannedAt, ')
          ..write('matchedTxnId: $matchedTxnId')
          ..write(')'))
        .toString();
  }
}

class $TipDismissalsTable extends TipDismissals
    with TableInfo<$TipDismissalsTable, TipDismissalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TipDismissalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dismissedAtMeta = const VerificationMeta(
    'dismissedAt',
  );
  @override
  late final GeneratedColumn<DateTime> dismissedAt = GeneratedColumn<DateTime>(
    'dismissed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, dismissedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tip_dismissals';
  @override
  VerificationContext validateIntegrity(
    Insertable<TipDismissalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('dismissed_at')) {
      context.handle(
        _dismissedAtMeta,
        dismissedAt.isAcceptableOrUnknown(
          data['dismissed_at']!,
          _dismissedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dismissedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TipDismissalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TipDismissalRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dismissedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}dismissed_at'],
      )!,
    );
  }

  @override
  $TipDismissalsTable createAlias(String alias) {
    return $TipDismissalsTable(attachedDatabase, alias);
  }
}

class TipDismissalRow extends DataClass implements Insertable<TipDismissalRow> {
  final String id;
  final DateTime dismissedAt;
  const TipDismissalRow({required this.id, required this.dismissedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['dismissed_at'] = Variable<DateTime>(dismissedAt);
    return map;
  }

  TipDismissalsCompanion toCompanion(bool nullToAbsent) {
    return TipDismissalsCompanion(
      id: Value(id),
      dismissedAt: Value(dismissedAt),
    );
  }

  factory TipDismissalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TipDismissalRow(
      id: serializer.fromJson<String>(json['id']),
      dismissedAt: serializer.fromJson<DateTime>(json['dismissedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dismissedAt': serializer.toJson<DateTime>(dismissedAt),
    };
  }

  TipDismissalRow copyWith({String? id, DateTime? dismissedAt}) =>
      TipDismissalRow(
        id: id ?? this.id,
        dismissedAt: dismissedAt ?? this.dismissedAt,
      );
  TipDismissalRow copyWithCompanion(TipDismissalsCompanion data) {
    return TipDismissalRow(
      id: data.id.present ? data.id.value : this.id,
      dismissedAt: data.dismissedAt.present
          ? data.dismissedAt.value
          : this.dismissedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TipDismissalRow(')
          ..write('id: $id, ')
          ..write('dismissedAt: $dismissedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, dismissedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TipDismissalRow &&
          other.id == this.id &&
          other.dismissedAt == this.dismissedAt);
}

class TipDismissalsCompanion extends UpdateCompanion<TipDismissalRow> {
  final Value<String> id;
  final Value<DateTime> dismissedAt;
  final Value<int> rowid;
  const TipDismissalsCompanion({
    this.id = const Value.absent(),
    this.dismissedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TipDismissalsCompanion.insert({
    required String id,
    required DateTime dismissedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dismissedAt = Value(dismissedAt);
  static Insertable<TipDismissalRow> custom({
    Expression<String>? id,
    Expression<DateTime>? dismissedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dismissedAt != null) 'dismissed_at': dismissedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TipDismissalsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? dismissedAt,
    Value<int>? rowid,
  }) {
    return TipDismissalsCompanion(
      id: id ?? this.id,
      dismissedAt: dismissedAt ?? this.dismissedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dismissedAt.present) {
      map['dismissed_at'] = Variable<DateTime>(dismissedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TipDismissalsCompanion(')
          ..write('id: $id, ')
          ..write('dismissedAt: $dismissedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EmailSendersTable extends EmailSenders
    with TableInfo<$EmailSendersTable, EmailSenderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EmailSendersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bankIdMeta = const VerificationMeta('bankId');
  @override
  late final GeneratedColumn<String> bankId = GeneratedColumn<String>(
    'bank_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [address, bankId, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'email_senders';
  @override
  VerificationContext validateIntegrity(
    Insertable<EmailSenderRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    } else if (isInserting) {
      context.missing(_addressMeta);
    }
    if (data.containsKey('bank_id')) {
      context.handle(
        _bankIdMeta,
        bankId.isAcceptableOrUnknown(data['bank_id']!, _bankIdMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {address};
  @override
  EmailSenderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EmailSenderRow(
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      )!,
      bankId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bank_id'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $EmailSendersTable createAlias(String alias) {
    return $EmailSendersTable(attachedDatabase, alias);
  }
}

class EmailSenderRow extends DataClass implements Insertable<EmailSenderRow> {
  final String address;
  final String? bankId;
  final DateTime addedAt;
  const EmailSenderRow({
    required this.address,
    this.bankId,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['address'] = Variable<String>(address);
    if (!nullToAbsent || bankId != null) {
      map['bank_id'] = Variable<String>(bankId);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  EmailSendersCompanion toCompanion(bool nullToAbsent) {
    return EmailSendersCompanion(
      address: Value(address),
      bankId: bankId == null && nullToAbsent
          ? const Value.absent()
          : Value(bankId),
      addedAt: Value(addedAt),
    );
  }

  factory EmailSenderRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EmailSenderRow(
      address: serializer.fromJson<String>(json['address']),
      bankId: serializer.fromJson<String?>(json['bankId']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'address': serializer.toJson<String>(address),
      'bankId': serializer.toJson<String?>(bankId),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  EmailSenderRow copyWith({
    String? address,
    Value<String?> bankId = const Value.absent(),
    DateTime? addedAt,
  }) => EmailSenderRow(
    address: address ?? this.address,
    bankId: bankId.present ? bankId.value : this.bankId,
    addedAt: addedAt ?? this.addedAt,
  );
  EmailSenderRow copyWithCompanion(EmailSendersCompanion data) {
    return EmailSenderRow(
      address: data.address.present ? data.address.value : this.address,
      bankId: data.bankId.present ? data.bankId.value : this.bankId,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EmailSenderRow(')
          ..write('address: $address, ')
          ..write('bankId: $bankId, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(address, bankId, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EmailSenderRow &&
          other.address == this.address &&
          other.bankId == this.bankId &&
          other.addedAt == this.addedAt);
}

class EmailSendersCompanion extends UpdateCompanion<EmailSenderRow> {
  final Value<String> address;
  final Value<String?> bankId;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const EmailSendersCompanion({
    this.address = const Value.absent(),
    this.bankId = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EmailSendersCompanion.insert({
    required String address,
    this.bankId = const Value.absent(),
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : address = Value(address),
       addedAt = Value(addedAt);
  static Insertable<EmailSenderRow> custom({
    Expression<String>? address,
    Expression<String>? bankId,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (address != null) 'address': address,
      if (bankId != null) 'bank_id': bankId,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EmailSendersCompanion copyWith({
    Value<String>? address,
    Value<String?>? bankId,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return EmailSendersCompanion(
      address: address ?? this.address,
      bankId: bankId ?? this.bankId,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (bankId.present) {
      map['bank_id'] = Variable<String>(bankId.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EmailSendersCompanion(')
          ..write('address: $address, ')
          ..write('bankId: $bankId, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TxnGroupsTable extends TxnGroups
    with TableInfo<$TxnGroupsTable, GroupRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TxnGroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _memberKeyMeta = const VerificationMeta(
    'memberKey',
  );
  @override
  late final GeneratedColumn<String> memberKey = GeneratedColumn<String>(
    'member_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _decidedAtMeta = const VerificationMeta(
    'decidedAt',
  );
  @override
  late final GeneratedColumn<DateTime> decidedAt = GeneratedColumn<DateTime>(
    'decided_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    memberKey,
    status,
    createdAt,
    decidedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'txn_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<GroupRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('member_key')) {
      context.handle(
        _memberKeyMeta,
        memberKey.isAcceptableOrUnknown(data['member_key']!, _memberKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_memberKeyMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('decided_at')) {
      context.handle(
        _decidedAtMeta,
        decidedAt.isAcceptableOrUnknown(data['decided_at']!, _decidedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GroupRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GroupRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      memberKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}member_key'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      decidedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}decided_at'],
      ),
    );
  }

  @override
  $TxnGroupsTable createAlias(String alias) {
    return $TxnGroupsTable(attachedDatabase, alias);
  }
}

class GroupRow extends DataClass implements Insertable<GroupRow> {
  final int id;
  final String memberKey;
  final String status;
  final DateTime createdAt;
  final DateTime? decidedAt;
  const GroupRow({
    required this.id,
    required this.memberKey,
    required this.status,
    required this.createdAt,
    this.decidedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['member_key'] = Variable<String>(memberKey);
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || decidedAt != null) {
      map['decided_at'] = Variable<DateTime>(decidedAt);
    }
    return map;
  }

  TxnGroupsCompanion toCompanion(bool nullToAbsent) {
    return TxnGroupsCompanion(
      id: Value(id),
      memberKey: Value(memberKey),
      status: Value(status),
      createdAt: Value(createdAt),
      decidedAt: decidedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(decidedAt),
    );
  }

  factory GroupRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GroupRow(
      id: serializer.fromJson<int>(json['id']),
      memberKey: serializer.fromJson<String>(json['memberKey']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      decidedAt: serializer.fromJson<DateTime?>(json['decidedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'memberKey': serializer.toJson<String>(memberKey),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'decidedAt': serializer.toJson<DateTime?>(decidedAt),
    };
  }

  GroupRow copyWith({
    int? id,
    String? memberKey,
    String? status,
    DateTime? createdAt,
    Value<DateTime?> decidedAt = const Value.absent(),
  }) => GroupRow(
    id: id ?? this.id,
    memberKey: memberKey ?? this.memberKey,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
    decidedAt: decidedAt.present ? decidedAt.value : this.decidedAt,
  );
  GroupRow copyWithCompanion(TxnGroupsCompanion data) {
    return GroupRow(
      id: data.id.present ? data.id.value : this.id,
      memberKey: data.memberKey.present ? data.memberKey.value : this.memberKey,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      decidedAt: data.decidedAt.present ? data.decidedAt.value : this.decidedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GroupRow(')
          ..write('id: $id, ')
          ..write('memberKey: $memberKey, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('decidedAt: $decidedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, memberKey, status, createdAt, decidedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GroupRow &&
          other.id == this.id &&
          other.memberKey == this.memberKey &&
          other.status == this.status &&
          other.createdAt == this.createdAt &&
          other.decidedAt == this.decidedAt);
}

class TxnGroupsCompanion extends UpdateCompanion<GroupRow> {
  final Value<int> id;
  final Value<String> memberKey;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<DateTime?> decidedAt;
  const TxnGroupsCompanion({
    this.id = const Value.absent(),
    this.memberKey = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.decidedAt = const Value.absent(),
  });
  TxnGroupsCompanion.insert({
    this.id = const Value.absent(),
    required String memberKey,
    required String status,
    required DateTime createdAt,
    this.decidedAt = const Value.absent(),
  }) : memberKey = Value(memberKey),
       status = Value(status),
       createdAt = Value(createdAt);
  static Insertable<GroupRow> custom({
    Expression<int>? id,
    Expression<String>? memberKey,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? decidedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (memberKey != null) 'member_key': memberKey,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (decidedAt != null) 'decided_at': decidedAt,
    });
  }

  TxnGroupsCompanion copyWith({
    Value<int>? id,
    Value<String>? memberKey,
    Value<String>? status,
    Value<DateTime>? createdAt,
    Value<DateTime?>? decidedAt,
  }) {
    return TxnGroupsCompanion(
      id: id ?? this.id,
      memberKey: memberKey ?? this.memberKey,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      decidedAt: decidedAt ?? this.decidedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (memberKey.present) {
      map['member_key'] = Variable<String>(memberKey.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (decidedAt.present) {
      map['decided_at'] = Variable<DateTime>(decidedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TxnGroupsCompanion(')
          ..write('id: $id, ')
          ..write('memberKey: $memberKey, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('decidedAt: $decidedAt')
          ..write(')'))
        .toString();
  }
}

class $TxnGroupMembersTable extends TxnGroupMembers
    with TableInfo<$TxnGroupMembersTable, TxnGroupMember> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TxnGroupMembersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<int> groupId = GeneratedColumn<int>(
    'group_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _txnIdMeta = const VerificationMeta('txnId');
  @override
  late final GeneratedColumn<int> txnId = GeneratedColumn<int>(
    'txn_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [groupId, txnId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'txn_group_members';
  @override
  VerificationContext validateIntegrity(
    Insertable<TxnGroupMember> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    } else if (isInserting) {
      context.missing(_groupIdMeta);
    }
    if (data.containsKey('txn_id')) {
      context.handle(
        _txnIdMeta,
        txnId.isAcceptableOrUnknown(data['txn_id']!, _txnIdMeta),
      );
    } else if (isInserting) {
      context.missing(_txnIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {groupId, txnId};
  @override
  TxnGroupMember map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TxnGroupMember(
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group_id'],
      )!,
      txnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}txn_id'],
      )!,
    );
  }

  @override
  $TxnGroupMembersTable createAlias(String alias) {
    return $TxnGroupMembersTable(attachedDatabase, alias);
  }
}

class TxnGroupMember extends DataClass implements Insertable<TxnGroupMember> {
  final int groupId;
  final int txnId;
  const TxnGroupMember({required this.groupId, required this.txnId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['group_id'] = Variable<int>(groupId);
    map['txn_id'] = Variable<int>(txnId);
    return map;
  }

  TxnGroupMembersCompanion toCompanion(bool nullToAbsent) {
    return TxnGroupMembersCompanion(
      groupId: Value(groupId),
      txnId: Value(txnId),
    );
  }

  factory TxnGroupMember.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TxnGroupMember(
      groupId: serializer.fromJson<int>(json['groupId']),
      txnId: serializer.fromJson<int>(json['txnId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'groupId': serializer.toJson<int>(groupId),
      'txnId': serializer.toJson<int>(txnId),
    };
  }

  TxnGroupMember copyWith({int? groupId, int? txnId}) => TxnGroupMember(
    groupId: groupId ?? this.groupId,
    txnId: txnId ?? this.txnId,
  );
  TxnGroupMember copyWithCompanion(TxnGroupMembersCompanion data) {
    return TxnGroupMember(
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      txnId: data.txnId.present ? data.txnId.value : this.txnId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TxnGroupMember(')
          ..write('groupId: $groupId, ')
          ..write('txnId: $txnId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(groupId, txnId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TxnGroupMember &&
          other.groupId == this.groupId &&
          other.txnId == this.txnId);
}

class TxnGroupMembersCompanion extends UpdateCompanion<TxnGroupMember> {
  final Value<int> groupId;
  final Value<int> txnId;
  final Value<int> rowid;
  const TxnGroupMembersCompanion({
    this.groupId = const Value.absent(),
    this.txnId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TxnGroupMembersCompanion.insert({
    required int groupId,
    required int txnId,
    this.rowid = const Value.absent(),
  }) : groupId = Value(groupId),
       txnId = Value(txnId);
  static Insertable<TxnGroupMember> custom({
    Expression<int>? groupId,
    Expression<int>? txnId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (groupId != null) 'group_id': groupId,
      if (txnId != null) 'txn_id': txnId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TxnGroupMembersCompanion copyWith({
    Value<int>? groupId,
    Value<int>? txnId,
    Value<int>? rowid,
  }) {
    return TxnGroupMembersCompanion(
      groupId: groupId ?? this.groupId,
      txnId: txnId ?? this.txnId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (groupId.present) {
      map['group_id'] = Variable<int>(groupId.value);
    }
    if (txnId.present) {
      map['txn_id'] = Variable<int>(txnId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TxnGroupMembersCompanion(')
          ..write('groupId: $groupId, ')
          ..write('txnId: $txnId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomCategoriesTable extends CustomCategories
    with TableInfo<$CustomCategoriesTable, CustomCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorIndexMeta = const VerificationMeta(
    'colorIndex',
  );
  @override
  late final GeneratedColumn<int> colorIndex = GeneratedColumn<int>(
    'color_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, icon, colorIndex, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomCategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    if (data.containsKey('color_index')) {
      context.handle(
        _colorIndexMeta,
        colorIndex.isAcceptableOrUnknown(data['color_index']!, _colorIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_colorIndexMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomCategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      colorIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_index'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CustomCategoriesTable createAlias(String alias) {
    return $CustomCategoriesTable(attachedDatabase, alias);
  }
}

class CustomCategoryRow extends DataClass
    implements Insertable<CustomCategoryRow> {
  final String id;
  final String name;
  final String icon;
  final int colorIndex;
  final DateTime createdAt;
  const CustomCategoryRow({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorIndex,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon'] = Variable<String>(icon);
    map['color_index'] = Variable<int>(colorIndex);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CustomCategoriesCompanion toCompanion(bool nullToAbsent) {
    return CustomCategoriesCompanion(
      id: Value(id),
      name: Value(name),
      icon: Value(icon),
      colorIndex: Value(colorIndex),
      createdAt: Value(createdAt),
    );
  }

  factory CustomCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomCategoryRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String>(json['icon']),
      colorIndex: serializer.fromJson<int>(json['colorIndex']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String>(icon),
      'colorIndex': serializer.toJson<int>(colorIndex),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CustomCategoryRow copyWith({
    String? id,
    String? name,
    String? icon,
    int? colorIndex,
    DateTime? createdAt,
  }) => CustomCategoryRow(
    id: id ?? this.id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    colorIndex: colorIndex ?? this.colorIndex,
    createdAt: createdAt ?? this.createdAt,
  );
  CustomCategoryRow copyWithCompanion(CustomCategoriesCompanion data) {
    return CustomCategoryRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      colorIndex: data.colorIndex.present
          ? data.colorIndex.value
          : this.colorIndex,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomCategoryRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('colorIndex: $colorIndex, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, icon, colorIndex, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomCategoryRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.colorIndex == this.colorIndex &&
          other.createdAt == this.createdAt);
}

class CustomCategoriesCompanion extends UpdateCompanion<CustomCategoryRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> icon;
  final Value<int> colorIndex;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CustomCategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorIndex = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomCategoriesCompanion.insert({
    required String id,
    required String name,
    required String icon,
    required int colorIndex,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       icon = Value(icon),
       colorIndex = Value(colorIndex),
       createdAt = Value(createdAt);
  static Insertable<CustomCategoryRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<int>? colorIndex,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (colorIndex != null) 'color_index': colorIndex,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomCategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? icon,
    Value<int>? colorIndex,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return CustomCategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      colorIndex: colorIndex ?? this.colorIndex,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (colorIndex.present) {
      map['color_index'] = Variable<int>(colorIndex.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('colorIndex: $colorIndex, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SeenEmailsTable extends SeenEmails
    with TableInfo<$SeenEmailsTable, SeenEmailRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeenEmailsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _messageIdMeta = const VerificationMeta(
    'messageId',
  );
  @override
  late final GeneratedColumn<String> messageId = GeneratedColumn<String>(
    'message_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bundleVersionMeta = const VerificationMeta(
    'bundleVersion',
  );
  @override
  late final GeneratedColumn<int> bundleVersion = GeneratedColumn<int>(
    'bundle_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [messageId, bundleVersion];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seen_emails';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeenEmailRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('message_id')) {
      context.handle(
        _messageIdMeta,
        messageId.isAcceptableOrUnknown(data['message_id']!, _messageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_messageIdMeta);
    }
    if (data.containsKey('bundle_version')) {
      context.handle(
        _bundleVersionMeta,
        bundleVersion.isAcceptableOrUnknown(
          data['bundle_version']!,
          _bundleVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bundleVersionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {messageId};
  @override
  SeenEmailRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeenEmailRow(
      messageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message_id'],
      )!,
      bundleVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bundle_version'],
      )!,
    );
  }

  @override
  $SeenEmailsTable createAlias(String alias) {
    return $SeenEmailsTable(attachedDatabase, alias);
  }
}

class SeenEmailRow extends DataClass implements Insertable<SeenEmailRow> {
  final String messageId;
  final int bundleVersion;
  const SeenEmailRow({required this.messageId, required this.bundleVersion});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['message_id'] = Variable<String>(messageId);
    map['bundle_version'] = Variable<int>(bundleVersion);
    return map;
  }

  SeenEmailsCompanion toCompanion(bool nullToAbsent) {
    return SeenEmailsCompanion(
      messageId: Value(messageId),
      bundleVersion: Value(bundleVersion),
    );
  }

  factory SeenEmailRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeenEmailRow(
      messageId: serializer.fromJson<String>(json['messageId']),
      bundleVersion: serializer.fromJson<int>(json['bundleVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'messageId': serializer.toJson<String>(messageId),
      'bundleVersion': serializer.toJson<int>(bundleVersion),
    };
  }

  SeenEmailRow copyWith({String? messageId, int? bundleVersion}) =>
      SeenEmailRow(
        messageId: messageId ?? this.messageId,
        bundleVersion: bundleVersion ?? this.bundleVersion,
      );
  SeenEmailRow copyWithCompanion(SeenEmailsCompanion data) {
    return SeenEmailRow(
      messageId: data.messageId.present ? data.messageId.value : this.messageId,
      bundleVersion: data.bundleVersion.present
          ? data.bundleVersion.value
          : this.bundleVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeenEmailRow(')
          ..write('messageId: $messageId, ')
          ..write('bundleVersion: $bundleVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(messageId, bundleVersion);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeenEmailRow &&
          other.messageId == this.messageId &&
          other.bundleVersion == this.bundleVersion);
}

class SeenEmailsCompanion extends UpdateCompanion<SeenEmailRow> {
  final Value<String> messageId;
  final Value<int> bundleVersion;
  final Value<int> rowid;
  const SeenEmailsCompanion({
    this.messageId = const Value.absent(),
    this.bundleVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeenEmailsCompanion.insert({
    required String messageId,
    required int bundleVersion,
    this.rowid = const Value.absent(),
  }) : messageId = Value(messageId),
       bundleVersion = Value(bundleVersion);
  static Insertable<SeenEmailRow> custom({
    Expression<String>? messageId,
    Expression<int>? bundleVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (messageId != null) 'message_id': messageId,
      if (bundleVersion != null) 'bundle_version': bundleVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeenEmailsCompanion copyWith({
    Value<String>? messageId,
    Value<int>? bundleVersion,
    Value<int>? rowid,
  }) {
    return SeenEmailsCompanion(
      messageId: messageId ?? this.messageId,
      bundleVersion: bundleVersion ?? this.bundleVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (messageId.present) {
      map['message_id'] = Variable<String>(messageId.value);
    }
    if (bundleVersion.present) {
      map['bundle_version'] = Variable<int>(bundleVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeenEmailsCompanion(')
          ..write('messageId: $messageId, ')
          ..write('bundleVersion: $bundleVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuestionSnoozesTable extends QuestionSnoozes
    with TableInfo<$QuestionSnoozesTable, QuestionSnoozeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestionSnoozesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _snoozedAtMeta = const VerificationMeta(
    'snoozedAt',
  );
  @override
  late final GeneratedColumn<DateTime> snoozedAt = GeneratedColumn<DateTime>(
    'snoozed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, snoozedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'question_snoozes';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuestionSnoozeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('snoozed_at')) {
      context.handle(
        _snoozedAtMeta,
        snoozedAt.isAcceptableOrUnknown(data['snoozed_at']!, _snoozedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_snoozedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  QuestionSnoozeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuestionSnoozeRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      snoozedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}snoozed_at'],
      )!,
    );
  }

  @override
  $QuestionSnoozesTable createAlias(String alias) {
    return $QuestionSnoozesTable(attachedDatabase, alias);
  }
}

class QuestionSnoozeRow extends DataClass
    implements Insertable<QuestionSnoozeRow> {
  final String key;
  final DateTime snoozedAt;
  const QuestionSnoozeRow({required this.key, required this.snoozedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['snoozed_at'] = Variable<DateTime>(snoozedAt);
    return map;
  }

  QuestionSnoozesCompanion toCompanion(bool nullToAbsent) {
    return QuestionSnoozesCompanion(
      key: Value(key),
      snoozedAt: Value(snoozedAt),
    );
  }

  factory QuestionSnoozeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuestionSnoozeRow(
      key: serializer.fromJson<String>(json['key']),
      snoozedAt: serializer.fromJson<DateTime>(json['snoozedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'snoozedAt': serializer.toJson<DateTime>(snoozedAt),
    };
  }

  QuestionSnoozeRow copyWith({String? key, DateTime? snoozedAt}) =>
      QuestionSnoozeRow(
        key: key ?? this.key,
        snoozedAt: snoozedAt ?? this.snoozedAt,
      );
  QuestionSnoozeRow copyWithCompanion(QuestionSnoozesCompanion data) {
    return QuestionSnoozeRow(
      key: data.key.present ? data.key.value : this.key,
      snoozedAt: data.snoozedAt.present ? data.snoozedAt.value : this.snoozedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuestionSnoozeRow(')
          ..write('key: $key, ')
          ..write('snoozedAt: $snoozedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, snoozedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionSnoozeRow &&
          other.key == this.key &&
          other.snoozedAt == this.snoozedAt);
}

class QuestionSnoozesCompanion extends UpdateCompanion<QuestionSnoozeRow> {
  final Value<String> key;
  final Value<DateTime> snoozedAt;
  final Value<int> rowid;
  const QuestionSnoozesCompanion({
    this.key = const Value.absent(),
    this.snoozedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuestionSnoozesCompanion.insert({
    required String key,
    required DateTime snoozedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       snoozedAt = Value(snoozedAt);
  static Insertable<QuestionSnoozeRow> custom({
    Expression<String>? key,
    Expression<DateTime>? snoozedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (snoozedAt != null) 'snoozed_at': snoozedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuestionSnoozesCompanion copyWith({
    Value<String>? key,
    Value<DateTime>? snoozedAt,
    Value<int>? rowid,
  }) {
    return QuestionSnoozesCompanion(
      key: key ?? this.key,
      snoozedAt: snoozedAt ?? this.snoozedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (snoozedAt.present) {
      map['snoozed_at'] = Variable<DateTime>(snoozedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestionSnoozesCompanion(')
          ..write('key: $key, ')
          ..write('snoozedAt: $snoozedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PaymentPromptsTable extends PaymentPrompts
    with TableInfo<$PaymentPromptsTable, PaymentPromptRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PaymentPromptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _txnIdMeta = const VerificationMeta('txnId');
  @override
  late final GeneratedColumn<int> txnId = GeneratedColumn<int>(
    'txn_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notifiedAtMeta = const VerificationMeta(
    'notifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> notifiedAt = GeneratedColumn<DateTime>(
    'notified_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _clearedAtMeta = const VerificationMeta(
    'clearedAt',
  );
  @override
  late final GeneratedColumn<DateTime> clearedAt = GeneratedColumn<DateTime>(
    'cleared_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _handledAtMeta = const VerificationMeta(
    'handledAt',
  );
  @override
  late final GeneratedColumn<DateTime> handledAt = GeneratedColumn<DateTime>(
    'handled_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _handledHowMeta = const VerificationMeta(
    'handledHow',
  );
  @override
  late final GeneratedColumn<String> handledHow = GeneratedColumn<String>(
    'handled_how',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _snoozedAtMeta = const VerificationMeta(
    'snoozedAt',
  );
  @override
  late final GeneratedColumn<DateTime> snoozedAt = GeneratedColumn<DateTime>(
    'snoozed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    txnId,
    notifiedAt,
    clearedAt,
    handledAt,
    handledHow,
    snoozedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'payment_prompts';
  @override
  VerificationContext validateIntegrity(
    Insertable<PaymentPromptRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('txn_id')) {
      context.handle(
        _txnIdMeta,
        txnId.isAcceptableOrUnknown(data['txn_id']!, _txnIdMeta),
      );
    }
    if (data.containsKey('notified_at')) {
      context.handle(
        _notifiedAtMeta,
        notifiedAt.isAcceptableOrUnknown(data['notified_at']!, _notifiedAtMeta),
      );
    }
    if (data.containsKey('cleared_at')) {
      context.handle(
        _clearedAtMeta,
        clearedAt.isAcceptableOrUnknown(data['cleared_at']!, _clearedAtMeta),
      );
    }
    if (data.containsKey('handled_at')) {
      context.handle(
        _handledAtMeta,
        handledAt.isAcceptableOrUnknown(data['handled_at']!, _handledAtMeta),
      );
    }
    if (data.containsKey('handled_how')) {
      context.handle(
        _handledHowMeta,
        handledHow.isAcceptableOrUnknown(data['handled_how']!, _handledHowMeta),
      );
    }
    if (data.containsKey('snoozed_at')) {
      context.handle(
        _snoozedAtMeta,
        snoozedAt.isAcceptableOrUnknown(data['snoozed_at']!, _snoozedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {txnId};
  @override
  PaymentPromptRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PaymentPromptRow(
      txnId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}txn_id'],
      )!,
      notifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}notified_at'],
      ),
      clearedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cleared_at'],
      ),
      handledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}handled_at'],
      ),
      handledHow: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}handled_how'],
      ),
      snoozedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}snoozed_at'],
      ),
    );
  }

  @override
  $PaymentPromptsTable createAlias(String alias) {
    return $PaymentPromptsTable(attachedDatabase, alias);
  }
}

class PaymentPromptRow extends DataClass
    implements Insertable<PaymentPromptRow> {
  final int txnId;
  final DateTime? notifiedAt;
  final DateTime? clearedAt;
  final DateTime? handledAt;
  final String? handledHow;
  final DateTime? snoozedAt;
  const PaymentPromptRow({
    required this.txnId,
    this.notifiedAt,
    this.clearedAt,
    this.handledAt,
    this.handledHow,
    this.snoozedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['txn_id'] = Variable<int>(txnId);
    if (!nullToAbsent || notifiedAt != null) {
      map['notified_at'] = Variable<DateTime>(notifiedAt);
    }
    if (!nullToAbsent || clearedAt != null) {
      map['cleared_at'] = Variable<DateTime>(clearedAt);
    }
    if (!nullToAbsent || handledAt != null) {
      map['handled_at'] = Variable<DateTime>(handledAt);
    }
    if (!nullToAbsent || handledHow != null) {
      map['handled_how'] = Variable<String>(handledHow);
    }
    if (!nullToAbsent || snoozedAt != null) {
      map['snoozed_at'] = Variable<DateTime>(snoozedAt);
    }
    return map;
  }

  PaymentPromptsCompanion toCompanion(bool nullToAbsent) {
    return PaymentPromptsCompanion(
      txnId: Value(txnId),
      notifiedAt: notifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(notifiedAt),
      clearedAt: clearedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(clearedAt),
      handledAt: handledAt == null && nullToAbsent
          ? const Value.absent()
          : Value(handledAt),
      handledHow: handledHow == null && nullToAbsent
          ? const Value.absent()
          : Value(handledHow),
      snoozedAt: snoozedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(snoozedAt),
    );
  }

  factory PaymentPromptRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PaymentPromptRow(
      txnId: serializer.fromJson<int>(json['txnId']),
      notifiedAt: serializer.fromJson<DateTime?>(json['notifiedAt']),
      clearedAt: serializer.fromJson<DateTime?>(json['clearedAt']),
      handledAt: serializer.fromJson<DateTime?>(json['handledAt']),
      handledHow: serializer.fromJson<String?>(json['handledHow']),
      snoozedAt: serializer.fromJson<DateTime?>(json['snoozedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'txnId': serializer.toJson<int>(txnId),
      'notifiedAt': serializer.toJson<DateTime?>(notifiedAt),
      'clearedAt': serializer.toJson<DateTime?>(clearedAt),
      'handledAt': serializer.toJson<DateTime?>(handledAt),
      'handledHow': serializer.toJson<String?>(handledHow),
      'snoozedAt': serializer.toJson<DateTime?>(snoozedAt),
    };
  }

  PaymentPromptRow copyWith({
    int? txnId,
    Value<DateTime?> notifiedAt = const Value.absent(),
    Value<DateTime?> clearedAt = const Value.absent(),
    Value<DateTime?> handledAt = const Value.absent(),
    Value<String?> handledHow = const Value.absent(),
    Value<DateTime?> snoozedAt = const Value.absent(),
  }) => PaymentPromptRow(
    txnId: txnId ?? this.txnId,
    notifiedAt: notifiedAt.present ? notifiedAt.value : this.notifiedAt,
    clearedAt: clearedAt.present ? clearedAt.value : this.clearedAt,
    handledAt: handledAt.present ? handledAt.value : this.handledAt,
    handledHow: handledHow.present ? handledHow.value : this.handledHow,
    snoozedAt: snoozedAt.present ? snoozedAt.value : this.snoozedAt,
  );
  PaymentPromptRow copyWithCompanion(PaymentPromptsCompanion data) {
    return PaymentPromptRow(
      txnId: data.txnId.present ? data.txnId.value : this.txnId,
      notifiedAt: data.notifiedAt.present
          ? data.notifiedAt.value
          : this.notifiedAt,
      clearedAt: data.clearedAt.present ? data.clearedAt.value : this.clearedAt,
      handledAt: data.handledAt.present ? data.handledAt.value : this.handledAt,
      handledHow: data.handledHow.present
          ? data.handledHow.value
          : this.handledHow,
      snoozedAt: data.snoozedAt.present ? data.snoozedAt.value : this.snoozedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PaymentPromptRow(')
          ..write('txnId: $txnId, ')
          ..write('notifiedAt: $notifiedAt, ')
          ..write('clearedAt: $clearedAt, ')
          ..write('handledAt: $handledAt, ')
          ..write('handledHow: $handledHow, ')
          ..write('snoozedAt: $snoozedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    txnId,
    notifiedAt,
    clearedAt,
    handledAt,
    handledHow,
    snoozedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PaymentPromptRow &&
          other.txnId == this.txnId &&
          other.notifiedAt == this.notifiedAt &&
          other.clearedAt == this.clearedAt &&
          other.handledAt == this.handledAt &&
          other.handledHow == this.handledHow &&
          other.snoozedAt == this.snoozedAt);
}

class PaymentPromptsCompanion extends UpdateCompanion<PaymentPromptRow> {
  final Value<int> txnId;
  final Value<DateTime?> notifiedAt;
  final Value<DateTime?> clearedAt;
  final Value<DateTime?> handledAt;
  final Value<String?> handledHow;
  final Value<DateTime?> snoozedAt;
  const PaymentPromptsCompanion({
    this.txnId = const Value.absent(),
    this.notifiedAt = const Value.absent(),
    this.clearedAt = const Value.absent(),
    this.handledAt = const Value.absent(),
    this.handledHow = const Value.absent(),
    this.snoozedAt = const Value.absent(),
  });
  PaymentPromptsCompanion.insert({
    this.txnId = const Value.absent(),
    this.notifiedAt = const Value.absent(),
    this.clearedAt = const Value.absent(),
    this.handledAt = const Value.absent(),
    this.handledHow = const Value.absent(),
    this.snoozedAt = const Value.absent(),
  });
  static Insertable<PaymentPromptRow> custom({
    Expression<int>? txnId,
    Expression<DateTime>? notifiedAt,
    Expression<DateTime>? clearedAt,
    Expression<DateTime>? handledAt,
    Expression<String>? handledHow,
    Expression<DateTime>? snoozedAt,
  }) {
    return RawValuesInsertable({
      if (txnId != null) 'txn_id': txnId,
      if (notifiedAt != null) 'notified_at': notifiedAt,
      if (clearedAt != null) 'cleared_at': clearedAt,
      if (handledAt != null) 'handled_at': handledAt,
      if (handledHow != null) 'handled_how': handledHow,
      if (snoozedAt != null) 'snoozed_at': snoozedAt,
    });
  }

  PaymentPromptsCompanion copyWith({
    Value<int>? txnId,
    Value<DateTime?>? notifiedAt,
    Value<DateTime?>? clearedAt,
    Value<DateTime?>? handledAt,
    Value<String?>? handledHow,
    Value<DateTime?>? snoozedAt,
  }) {
    return PaymentPromptsCompanion(
      txnId: txnId ?? this.txnId,
      notifiedAt: notifiedAt ?? this.notifiedAt,
      clearedAt: clearedAt ?? this.clearedAt,
      handledAt: handledAt ?? this.handledAt,
      handledHow: handledHow ?? this.handledHow,
      snoozedAt: snoozedAt ?? this.snoozedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (txnId.present) {
      map['txn_id'] = Variable<int>(txnId.value);
    }
    if (notifiedAt.present) {
      map['notified_at'] = Variable<DateTime>(notifiedAt.value);
    }
    if (clearedAt.present) {
      map['cleared_at'] = Variable<DateTime>(clearedAt.value);
    }
    if (handledAt.present) {
      map['handled_at'] = Variable<DateTime>(handledAt.value);
    }
    if (handledHow.present) {
      map['handled_how'] = Variable<String>(handledHow.value);
    }
    if (snoozedAt.present) {
      map['snoozed_at'] = Variable<DateTime>(snoozedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PaymentPromptsCompanion(')
          ..write('txnId: $txnId, ')
          ..write('notifiedAt: $notifiedAt, ')
          ..write('clearedAt: $clearedAt, ')
          ..write('handledAt: $handledAt, ')
          ..write('handledHow: $handledHow, ')
          ..write('snoozedAt: $snoozedAt')
          ..write(')'))
        .toString();
  }
}

class $BalanceGapDismissalsTable extends BalanceGapDismissals
    with TableInfo<$BalanceGapDismissalsTable, BalanceGapDismissalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BalanceGapDismissalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bankMeta = const VerificationMeta('bank');
  @override
  late final GeneratedColumn<String> bank = GeneratedColumn<String>(
    'bank',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountLast4Meta = const VerificationMeta(
    'accountLast4',
  );
  @override
  late final GeneratedColumn<String> accountLast4 = GeneratedColumn<String>(
    'account_last4',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromEventIdMeta = const VerificationMeta(
    'fromEventId',
  );
  @override
  late final GeneratedColumn<int> fromEventId = GeneratedColumn<int>(
    'from_event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toEventIdMeta = const VerificationMeta(
    'toEventId',
  );
  @override
  late final GeneratedColumn<int> toEventId = GeneratedColumn<int>(
    'to_event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    bank,
    accountLast4,
    fromEventId,
    toEventId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'balance_gap_dismissals';
  @override
  VerificationContext validateIntegrity(
    Insertable<BalanceGapDismissalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('bank')) {
      context.handle(
        _bankMeta,
        bank.isAcceptableOrUnknown(data['bank']!, _bankMeta),
      );
    } else if (isInserting) {
      context.missing(_bankMeta);
    }
    if (data.containsKey('account_last4')) {
      context.handle(
        _accountLast4Meta,
        accountLast4.isAcceptableOrUnknown(
          data['account_last4']!,
          _accountLast4Meta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountLast4Meta);
    }
    if (data.containsKey('from_event_id')) {
      context.handle(
        _fromEventIdMeta,
        fromEventId.isAcceptableOrUnknown(
          data['from_event_id']!,
          _fromEventIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fromEventIdMeta);
    }
    if (data.containsKey('to_event_id')) {
      context.handle(
        _toEventIdMeta,
        toEventId.isAcceptableOrUnknown(data['to_event_id']!, _toEventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_toEventIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {fromEventId, toEventId};
  @override
  BalanceGapDismissalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BalanceGapDismissalRow(
      bank: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bank'],
      )!,
      accountLast4: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_last4'],
      )!,
      fromEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_event_id'],
      )!,
      toEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_event_id'],
      )!,
    );
  }

  @override
  $BalanceGapDismissalsTable createAlias(String alias) {
    return $BalanceGapDismissalsTable(attachedDatabase, alias);
  }
}

class BalanceGapDismissalRow extends DataClass
    implements Insertable<BalanceGapDismissalRow> {
  final String bank;
  final String accountLast4;
  final int fromEventId;
  final int toEventId;
  const BalanceGapDismissalRow({
    required this.bank,
    required this.accountLast4,
    required this.fromEventId,
    required this.toEventId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['bank'] = Variable<String>(bank);
    map['account_last4'] = Variable<String>(accountLast4);
    map['from_event_id'] = Variable<int>(fromEventId);
    map['to_event_id'] = Variable<int>(toEventId);
    return map;
  }

  BalanceGapDismissalsCompanion toCompanion(bool nullToAbsent) {
    return BalanceGapDismissalsCompanion(
      bank: Value(bank),
      accountLast4: Value(accountLast4),
      fromEventId: Value(fromEventId),
      toEventId: Value(toEventId),
    );
  }

  factory BalanceGapDismissalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BalanceGapDismissalRow(
      bank: serializer.fromJson<String>(json['bank']),
      accountLast4: serializer.fromJson<String>(json['accountLast4']),
      fromEventId: serializer.fromJson<int>(json['fromEventId']),
      toEventId: serializer.fromJson<int>(json['toEventId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bank': serializer.toJson<String>(bank),
      'accountLast4': serializer.toJson<String>(accountLast4),
      'fromEventId': serializer.toJson<int>(fromEventId),
      'toEventId': serializer.toJson<int>(toEventId),
    };
  }

  BalanceGapDismissalRow copyWith({
    String? bank,
    String? accountLast4,
    int? fromEventId,
    int? toEventId,
  }) => BalanceGapDismissalRow(
    bank: bank ?? this.bank,
    accountLast4: accountLast4 ?? this.accountLast4,
    fromEventId: fromEventId ?? this.fromEventId,
    toEventId: toEventId ?? this.toEventId,
  );
  BalanceGapDismissalRow copyWithCompanion(BalanceGapDismissalsCompanion data) {
    return BalanceGapDismissalRow(
      bank: data.bank.present ? data.bank.value : this.bank,
      accountLast4: data.accountLast4.present
          ? data.accountLast4.value
          : this.accountLast4,
      fromEventId: data.fromEventId.present
          ? data.fromEventId.value
          : this.fromEventId,
      toEventId: data.toEventId.present ? data.toEventId.value : this.toEventId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BalanceGapDismissalRow(')
          ..write('bank: $bank, ')
          ..write('accountLast4: $accountLast4, ')
          ..write('fromEventId: $fromEventId, ')
          ..write('toEventId: $toEventId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bank, accountLast4, fromEventId, toEventId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BalanceGapDismissalRow &&
          other.bank == this.bank &&
          other.accountLast4 == this.accountLast4 &&
          other.fromEventId == this.fromEventId &&
          other.toEventId == this.toEventId);
}

class BalanceGapDismissalsCompanion
    extends UpdateCompanion<BalanceGapDismissalRow> {
  final Value<String> bank;
  final Value<String> accountLast4;
  final Value<int> fromEventId;
  final Value<int> toEventId;
  final Value<int> rowid;
  const BalanceGapDismissalsCompanion({
    this.bank = const Value.absent(),
    this.accountLast4 = const Value.absent(),
    this.fromEventId = const Value.absent(),
    this.toEventId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BalanceGapDismissalsCompanion.insert({
    required String bank,
    required String accountLast4,
    required int fromEventId,
    required int toEventId,
    this.rowid = const Value.absent(),
  }) : bank = Value(bank),
       accountLast4 = Value(accountLast4),
       fromEventId = Value(fromEventId),
       toEventId = Value(toEventId);
  static Insertable<BalanceGapDismissalRow> custom({
    Expression<String>? bank,
    Expression<String>? accountLast4,
    Expression<int>? fromEventId,
    Expression<int>? toEventId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bank != null) 'bank': bank,
      if (accountLast4 != null) 'account_last4': accountLast4,
      if (fromEventId != null) 'from_event_id': fromEventId,
      if (toEventId != null) 'to_event_id': toEventId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BalanceGapDismissalsCompanion copyWith({
    Value<String>? bank,
    Value<String>? accountLast4,
    Value<int>? fromEventId,
    Value<int>? toEventId,
    Value<int>? rowid,
  }) {
    return BalanceGapDismissalsCompanion(
      bank: bank ?? this.bank,
      accountLast4: accountLast4 ?? this.accountLast4,
      fromEventId: fromEventId ?? this.fromEventId,
      toEventId: toEventId ?? this.toEventId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bank.present) {
      map['bank'] = Variable<String>(bank.value);
    }
    if (accountLast4.present) {
      map['account_last4'] = Variable<String>(accountLast4.value);
    }
    if (fromEventId.present) {
      map['from_event_id'] = Variable<int>(fromEventId.value);
    }
    if (toEventId.present) {
      map['to_event_id'] = Variable<int>(toEventId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BalanceGapDismissalsCompanion(')
          ..write('bank: $bank, ')
          ..write('accountLast4: $accountLast4, ')
          ..write('fromEventId: $fromEventId, ')
          ..write('toEventId: $toEventId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomSubcategoriesTable extends CustomSubcategories
    with TableInfo<$CustomSubcategoriesTable, CustomSubcategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomSubcategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, category, name, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_subcategories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomSubcategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomSubcategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomSubcategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CustomSubcategoriesTable createAlias(String alias) {
    return $CustomSubcategoriesTable(attachedDatabase, alias);
  }
}

class CustomSubcategoryRow extends DataClass
    implements Insertable<CustomSubcategoryRow> {
  final String id;
  final String category;
  final String name;
  final DateTime createdAt;
  const CustomSubcategoryRow({
    required this.id,
    required this.category,
    required this.name,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category'] = Variable<String>(category);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CustomSubcategoriesCompanion toCompanion(bool nullToAbsent) {
    return CustomSubcategoriesCompanion(
      id: Value(id),
      category: Value(category),
      name: Value(name),
      createdAt: Value(createdAt),
    );
  }

  factory CustomSubcategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomSubcategoryRow(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<String>(category),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CustomSubcategoryRow copyWith({
    String? id,
    String? category,
    String? name,
    DateTime? createdAt,
  }) => CustomSubcategoryRow(
    id: id ?? this.id,
    category: category ?? this.category,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
  );
  CustomSubcategoryRow copyWithCompanion(CustomSubcategoriesCompanion data) {
    return CustomSubcategoryRow(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomSubcategoryRow(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, category, name, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomSubcategoryRow &&
          other.id == this.id &&
          other.category == this.category &&
          other.name == this.name &&
          other.createdAt == this.createdAt);
}

class CustomSubcategoriesCompanion
    extends UpdateCompanion<CustomSubcategoryRow> {
  final Value<String> id;
  final Value<String> category;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CustomSubcategoriesCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomSubcategoriesCompanion.insert({
    required String id,
    required String category,
    required String name,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<CustomSubcategoryRow> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomSubcategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? category,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return CustomSubcategoriesCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomSubcategoriesCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomBudgetsTable extends CustomBudgets
    with TableInfo<$CustomBudgetsTable, CustomBudgetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomBudgetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountPaiseMeta = const VerificationMeta(
    'amountPaise',
  );
  @override
  late final GeneratedColumn<int> amountPaise = GeneratedColumn<int>(
    'amount_paise',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _periodMeta = const VerificationMeta('period');
  @override
  late final GeneratedColumn<String> period = GeneratedColumn<String>(
    'period',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _firstDayMeta = const VerificationMeta(
    'firstDay',
  );
  @override
  late final GeneratedColumn<String> firstDay = GeneratedColumn<String>(
    'first_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDayMeta = const VerificationMeta(
    'lastDay',
  );
  @override
  late final GeneratedColumn<String> lastDay = GeneratedColumn<String>(
    'last_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoriesMeta = const VerificationMeta(
    'categories',
  );
  @override
  late final GeneratedColumn<String> categories = GeneratedColumn<String>(
    'categories',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payeesMeta = const VerificationMeta('payees');
  @override
  late final GeneratedColumn<String> payees = GeneratedColumn<String>(
    'payees',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    amountPaise,
    period,
    firstDay,
    lastDay,
    categories,
    payees,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_budgets';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomBudgetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('amount_paise')) {
      context.handle(
        _amountPaiseMeta,
        amountPaise.isAcceptableOrUnknown(
          data['amount_paise']!,
          _amountPaiseMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountPaiseMeta);
    }
    if (data.containsKey('period')) {
      context.handle(
        _periodMeta,
        period.isAcceptableOrUnknown(data['period']!, _periodMeta),
      );
    } else if (isInserting) {
      context.missing(_periodMeta);
    }
    if (data.containsKey('first_day')) {
      context.handle(
        _firstDayMeta,
        firstDay.isAcceptableOrUnknown(data['first_day']!, _firstDayMeta),
      );
    }
    if (data.containsKey('last_day')) {
      context.handle(
        _lastDayMeta,
        lastDay.isAcceptableOrUnknown(data['last_day']!, _lastDayMeta),
      );
    }
    if (data.containsKey('categories')) {
      context.handle(
        _categoriesMeta,
        categories.isAcceptableOrUnknown(data['categories']!, _categoriesMeta),
      );
    } else if (isInserting) {
      context.missing(_categoriesMeta);
    }
    if (data.containsKey('payees')) {
      context.handle(
        _payeesMeta,
        payees.isAcceptableOrUnknown(data['payees']!, _payeesMeta),
      );
    } else if (isInserting) {
      context.missing(_payeesMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomBudgetRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomBudgetRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      amountPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_paise'],
      )!,
      period: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}period'],
      )!,
      firstDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}first_day'],
      ),
      lastDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_day'],
      ),
      categories: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categories'],
      )!,
      payees: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payees'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CustomBudgetsTable createAlias(String alias) {
    return $CustomBudgetsTable(attachedDatabase, alias);
  }
}

class CustomBudgetRow extends DataClass implements Insertable<CustomBudgetRow> {
  final int id;
  final String name;
  final int amountPaise;

  /// `BudgetPeriod.name`.
  final String period;
  final String? firstDay;
  final String? lastDay;
  final String categories;
  final String payees;
  final DateTime createdAt;
  const CustomBudgetRow({
    required this.id,
    required this.name,
    required this.amountPaise,
    required this.period,
    this.firstDay,
    this.lastDay,
    required this.categories,
    required this.payees,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['amount_paise'] = Variable<int>(amountPaise);
    map['period'] = Variable<String>(period);
    if (!nullToAbsent || firstDay != null) {
      map['first_day'] = Variable<String>(firstDay);
    }
    if (!nullToAbsent || lastDay != null) {
      map['last_day'] = Variable<String>(lastDay);
    }
    map['categories'] = Variable<String>(categories);
    map['payees'] = Variable<String>(payees);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CustomBudgetsCompanion toCompanion(bool nullToAbsent) {
    return CustomBudgetsCompanion(
      id: Value(id),
      name: Value(name),
      amountPaise: Value(amountPaise),
      period: Value(period),
      firstDay: firstDay == null && nullToAbsent
          ? const Value.absent()
          : Value(firstDay),
      lastDay: lastDay == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDay),
      categories: Value(categories),
      payees: Value(payees),
      createdAt: Value(createdAt),
    );
  }

  factory CustomBudgetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomBudgetRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      amountPaise: serializer.fromJson<int>(json['amountPaise']),
      period: serializer.fromJson<String>(json['period']),
      firstDay: serializer.fromJson<String?>(json['firstDay']),
      lastDay: serializer.fromJson<String?>(json['lastDay']),
      categories: serializer.fromJson<String>(json['categories']),
      payees: serializer.fromJson<String>(json['payees']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'amountPaise': serializer.toJson<int>(amountPaise),
      'period': serializer.toJson<String>(period),
      'firstDay': serializer.toJson<String?>(firstDay),
      'lastDay': serializer.toJson<String?>(lastDay),
      'categories': serializer.toJson<String>(categories),
      'payees': serializer.toJson<String>(payees),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CustomBudgetRow copyWith({
    int? id,
    String? name,
    int? amountPaise,
    String? period,
    Value<String?> firstDay = const Value.absent(),
    Value<String?> lastDay = const Value.absent(),
    String? categories,
    String? payees,
    DateTime? createdAt,
  }) => CustomBudgetRow(
    id: id ?? this.id,
    name: name ?? this.name,
    amountPaise: amountPaise ?? this.amountPaise,
    period: period ?? this.period,
    firstDay: firstDay.present ? firstDay.value : this.firstDay,
    lastDay: lastDay.present ? lastDay.value : this.lastDay,
    categories: categories ?? this.categories,
    payees: payees ?? this.payees,
    createdAt: createdAt ?? this.createdAt,
  );
  CustomBudgetRow copyWithCompanion(CustomBudgetsCompanion data) {
    return CustomBudgetRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      amountPaise: data.amountPaise.present
          ? data.amountPaise.value
          : this.amountPaise,
      period: data.period.present ? data.period.value : this.period,
      firstDay: data.firstDay.present ? data.firstDay.value : this.firstDay,
      lastDay: data.lastDay.present ? data.lastDay.value : this.lastDay,
      categories: data.categories.present
          ? data.categories.value
          : this.categories,
      payees: data.payees.present ? data.payees.value : this.payees,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomBudgetRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('period: $period, ')
          ..write('firstDay: $firstDay, ')
          ..write('lastDay: $lastDay, ')
          ..write('categories: $categories, ')
          ..write('payees: $payees, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    amountPaise,
    period,
    firstDay,
    lastDay,
    categories,
    payees,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomBudgetRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.amountPaise == this.amountPaise &&
          other.period == this.period &&
          other.firstDay == this.firstDay &&
          other.lastDay == this.lastDay &&
          other.categories == this.categories &&
          other.payees == this.payees &&
          other.createdAt == this.createdAt);
}

class CustomBudgetsCompanion extends UpdateCompanion<CustomBudgetRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> amountPaise;
  final Value<String> period;
  final Value<String?> firstDay;
  final Value<String?> lastDay;
  final Value<String> categories;
  final Value<String> payees;
  final Value<DateTime> createdAt;
  const CustomBudgetsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.amountPaise = const Value.absent(),
    this.period = const Value.absent(),
    this.firstDay = const Value.absent(),
    this.lastDay = const Value.absent(),
    this.categories = const Value.absent(),
    this.payees = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  CustomBudgetsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required int amountPaise,
    required String period,
    this.firstDay = const Value.absent(),
    this.lastDay = const Value.absent(),
    required String categories,
    required String payees,
    required DateTime createdAt,
  }) : name = Value(name),
       amountPaise = Value(amountPaise),
       period = Value(period),
       categories = Value(categories),
       payees = Value(payees),
       createdAt = Value(createdAt);
  static Insertable<CustomBudgetRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? amountPaise,
    Expression<String>? period,
    Expression<String>? firstDay,
    Expression<String>? lastDay,
    Expression<String>? categories,
    Expression<String>? payees,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (amountPaise != null) 'amount_paise': amountPaise,
      if (period != null) 'period': period,
      if (firstDay != null) 'first_day': firstDay,
      if (lastDay != null) 'last_day': lastDay,
      if (categories != null) 'categories': categories,
      if (payees != null) 'payees': payees,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  CustomBudgetsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? amountPaise,
    Value<String>? period,
    Value<String?>? firstDay,
    Value<String?>? lastDay,
    Value<String>? categories,
    Value<String>? payees,
    Value<DateTime>? createdAt,
  }) {
    return CustomBudgetsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      amountPaise: amountPaise ?? this.amountPaise,
      period: period ?? this.period,
      firstDay: firstDay ?? this.firstDay,
      lastDay: lastDay ?? this.lastDay,
      categories: categories ?? this.categories,
      payees: payees ?? this.payees,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (amountPaise.present) {
      map['amount_paise'] = Variable<int>(amountPaise.value);
    }
    if (period.present) {
      map['period'] = Variable<String>(period.value);
    }
    if (firstDay.present) {
      map['first_day'] = Variable<String>(firstDay.value);
    }
    if (lastDay.present) {
      map['last_day'] = Variable<String>(lastDay.value);
    }
    if (categories.present) {
      map['categories'] = Variable<String>(categories.value);
    }
    if (payees.present) {
      map['payees'] = Variable<String>(payees.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomBudgetsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('amountPaise: $amountPaise, ')
          ..write('period: $period, ')
          ..write('firstDay: $firstDay, ')
          ..write('lastDay: $lastDay, ')
          ..write('categories: $categories, ')
          ..write('payees: $payees, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$FincyDatabase extends GeneratedDatabase {
  _$FincyDatabase(QueryExecutor e) : super(e);
  $FincyDatabaseManager get managers => $FincyDatabaseManager(this);
  late final $SourceEventsTable sourceEvents = $SourceEventsTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $TxnEventsTable txnEvents = $TxnEventsTable(this);
  late final $IngestStatsTable ingestStats = $IngestStatsTable(this);
  late final $CursorsTable cursors = $CursorsTable(this);
  late final $BudgetsTable budgets = $BudgetsTable(this);
  late final $CategoryRulesTable categoryRules = $CategoryRulesTable(this);
  late final $TxnClassificationTable txnClassification =
      $TxnClassificationTable(this);
  late final $UserDecisionsTable userDecisions = $UserDecisionsTable(this);
  late final $PatternCandidatesTable patternCandidates =
      $PatternCandidatesTable(this);
  late final $ScanIntentsTable scanIntents = $ScanIntentsTable(this);
  late final $TipDismissalsTable tipDismissals = $TipDismissalsTable(this);
  late final $EmailSendersTable emailSenders = $EmailSendersTable(this);
  late final $TxnGroupsTable txnGroups = $TxnGroupsTable(this);
  late final $TxnGroupMembersTable txnGroupMembers = $TxnGroupMembersTable(
    this,
  );
  late final $CustomCategoriesTable customCategories = $CustomCategoriesTable(
    this,
  );
  late final $SeenEmailsTable seenEmails = $SeenEmailsTable(this);
  late final $QuestionSnoozesTable questionSnoozes = $QuestionSnoozesTable(
    this,
  );
  late final $PaymentPromptsTable paymentPrompts = $PaymentPromptsTable(this);
  late final $BalanceGapDismissalsTable balanceGapDismissals =
      $BalanceGapDismissalsTable(this);
  late final $CustomSubcategoriesTable customSubcategories =
      $CustomSubcategoriesTable(this);
  late final $CustomBudgetsTable customBudgets = $CustomBudgetsTable(this);
  late final Index sourceEventsInboxId = Index(
    'source_events_inbox_id',
    'CREATE INDEX source_events_inbox_id ON source_events (inbox_id)',
  );
  late final Index sourceEventsFingerprint = Index(
    'source_events_fingerprint',
    'CREATE INDEX source_events_fingerprint ON source_events (fingerprint)',
  );
  late final Index sourceEventsReference = Index(
    'source_events_reference',
    'CREATE INDEX source_events_reference ON source_events (reference)',
  );
  late final Index sourceEventsChannelExternal = Index(
    'source_events_channel_external',
    'CREATE UNIQUE INDEX source_events_channel_external ON source_events (channel, external_id)',
  );
  late final Index transactionsOccurredAt = Index(
    'transactions_occurred_at',
    'CREATE INDEX transactions_occurred_at ON transactions (occurred_at)',
  );
  late final Index txnGroupsMemberKey = Index(
    'txn_groups_member_key',
    'CREATE UNIQUE INDEX txn_groups_member_key ON txn_groups (member_key)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    sourceEvents,
    transactions,
    txnEvents,
    ingestStats,
    cursors,
    budgets,
    categoryRules,
    txnClassification,
    userDecisions,
    patternCandidates,
    scanIntents,
    tipDismissals,
    emailSenders,
    txnGroups,
    txnGroupMembers,
    customCategories,
    seenEmails,
    questionSnoozes,
    paymentPrompts,
    balanceGapDismissals,
    customSubcategories,
    customBudgets,
    sourceEventsInboxId,
    sourceEventsFingerprint,
    sourceEventsReference,
    sourceEventsChannelExternal,
    transactionsOccurredAt,
    txnGroupsMemberKey,
  ];
}

typedef $$SourceEventsTableCreateCompanionBuilder =
    SourceEventsCompanion Function({
      Value<int> id,
      required String sender,
      Value<int?> inboxId,
      required String fingerprint,
      required DateTime receivedAt,
      required String outcome,
      Value<String?> reason,
      Value<int?> bundleVersion,
      Value<String?> templateId,
      Value<int?> templateRev,
      Value<int?> amountPaise,
      Value<String?> direction,
      Value<DateTime?> occurredAt,
      Value<String?> bank,
      Value<String?> accountLast4,
      Value<String?> counterparty,
      Value<String?> upiId,
      Value<String?> reference,
      Value<String?> method,
      Value<String> channel,
      Value<String?> externalId,
      Value<int?> balancePaise,
    });
typedef $$SourceEventsTableUpdateCompanionBuilder =
    SourceEventsCompanion Function({
      Value<int> id,
      Value<String> sender,
      Value<int?> inboxId,
      Value<String> fingerprint,
      Value<DateTime> receivedAt,
      Value<String> outcome,
      Value<String?> reason,
      Value<int?> bundleVersion,
      Value<String?> templateId,
      Value<int?> templateRev,
      Value<int?> amountPaise,
      Value<String?> direction,
      Value<DateTime?> occurredAt,
      Value<String?> bank,
      Value<String?> accountLast4,
      Value<String?> counterparty,
      Value<String?> upiId,
      Value<String?> reference,
      Value<String?> method,
      Value<String> channel,
      Value<String?> externalId,
      Value<int?> balancePaise,
    });

class $$SourceEventsTableFilterComposer
    extends Composer<_$FincyDatabase, $SourceEventsTable> {
  $$SourceEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inboxId => $composableBuilder(
    column: $table.inboxId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get receivedAt => $composableBuilder(
    column: $table.receivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bundleVersion => $composableBuilder(
    column: $table.bundleVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get templateRev => $composableBuilder(
    column: $table.templateRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bank => $composableBuilder(
    column: $table.bank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get upiId => $composableBuilder(
    column: $table.upiId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get balancePaise => $composableBuilder(
    column: $table.balancePaise,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SourceEventsTableOrderingComposer
    extends Composer<_$FincyDatabase, $SourceEventsTable> {
  $$SourceEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inboxId => $composableBuilder(
    column: $table.inboxId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get receivedAt => $composableBuilder(
    column: $table.receivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outcome => $composableBuilder(
    column: $table.outcome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bundleVersion => $composableBuilder(
    column: $table.bundleVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get templateRev => $composableBuilder(
    column: $table.templateRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bank => $composableBuilder(
    column: $table.bank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get upiId => $composableBuilder(
    column: $table.upiId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get balancePaise => $composableBuilder(
    column: $table.balancePaise,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SourceEventsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $SourceEventsTable> {
  $$SourceEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sender =>
      $composableBuilder(column: $table.sender, builder: (column) => column);

  GeneratedColumn<int> get inboxId =>
      $composableBuilder(column: $table.inboxId, builder: (column) => column);

  GeneratedColumn<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get receivedAt => $composableBuilder(
    column: $table.receivedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outcome =>
      $composableBuilder(column: $table.outcome, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<int> get bundleVersion => $composableBuilder(
    column: $table.bundleVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get templateRev => $composableBuilder(
    column: $table.templateRev,
    builder: (column) => column,
  );

  GeneratedColumn<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => column,
  );

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bank =>
      $composableBuilder(column: $table.bank, builder: (column) => column);

  GeneratedColumn<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => column,
  );

  GeneratedColumn<String> get upiId =>
      $composableBuilder(column: $table.upiId, builder: (column) => column);

  GeneratedColumn<String> get reference =>
      $composableBuilder(column: $table.reference, builder: (column) => column);

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get balancePaise => $composableBuilder(
    column: $table.balancePaise,
    builder: (column) => column,
  );
}

class $$SourceEventsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $SourceEventsTable,
          SourceEvent,
          $$SourceEventsTableFilterComposer,
          $$SourceEventsTableOrderingComposer,
          $$SourceEventsTableAnnotationComposer,
          $$SourceEventsTableCreateCompanionBuilder,
          $$SourceEventsTableUpdateCompanionBuilder,
          (
            SourceEvent,
            BaseReferences<_$FincyDatabase, $SourceEventsTable, SourceEvent>,
          ),
          SourceEvent,
          PrefetchHooks Function()
        > {
  $$SourceEventsTableTableManager(_$FincyDatabase db, $SourceEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SourceEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SourceEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SourceEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> sender = const Value.absent(),
                Value<int?> inboxId = const Value.absent(),
                Value<String> fingerprint = const Value.absent(),
                Value<DateTime> receivedAt = const Value.absent(),
                Value<String> outcome = const Value.absent(),
                Value<String?> reason = const Value.absent(),
                Value<int?> bundleVersion = const Value.absent(),
                Value<String?> templateId = const Value.absent(),
                Value<int?> templateRev = const Value.absent(),
                Value<int?> amountPaise = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<DateTime?> occurredAt = const Value.absent(),
                Value<String?> bank = const Value.absent(),
                Value<String?> accountLast4 = const Value.absent(),
                Value<String?> counterparty = const Value.absent(),
                Value<String?> upiId = const Value.absent(),
                Value<String?> reference = const Value.absent(),
                Value<String?> method = const Value.absent(),
                Value<String> channel = const Value.absent(),
                Value<String?> externalId = const Value.absent(),
                Value<int?> balancePaise = const Value.absent(),
              }) => SourceEventsCompanion(
                id: id,
                sender: sender,
                inboxId: inboxId,
                fingerprint: fingerprint,
                receivedAt: receivedAt,
                outcome: outcome,
                reason: reason,
                bundleVersion: bundleVersion,
                templateId: templateId,
                templateRev: templateRev,
                amountPaise: amountPaise,
                direction: direction,
                occurredAt: occurredAt,
                bank: bank,
                accountLast4: accountLast4,
                counterparty: counterparty,
                upiId: upiId,
                reference: reference,
                method: method,
                channel: channel,
                externalId: externalId,
                balancePaise: balancePaise,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String sender,
                Value<int?> inboxId = const Value.absent(),
                required String fingerprint,
                required DateTime receivedAt,
                required String outcome,
                Value<String?> reason = const Value.absent(),
                Value<int?> bundleVersion = const Value.absent(),
                Value<String?> templateId = const Value.absent(),
                Value<int?> templateRev = const Value.absent(),
                Value<int?> amountPaise = const Value.absent(),
                Value<String?> direction = const Value.absent(),
                Value<DateTime?> occurredAt = const Value.absent(),
                Value<String?> bank = const Value.absent(),
                Value<String?> accountLast4 = const Value.absent(),
                Value<String?> counterparty = const Value.absent(),
                Value<String?> upiId = const Value.absent(),
                Value<String?> reference = const Value.absent(),
                Value<String?> method = const Value.absent(),
                Value<String> channel = const Value.absent(),
                Value<String?> externalId = const Value.absent(),
                Value<int?> balancePaise = const Value.absent(),
              }) => SourceEventsCompanion.insert(
                id: id,
                sender: sender,
                inboxId: inboxId,
                fingerprint: fingerprint,
                receivedAt: receivedAt,
                outcome: outcome,
                reason: reason,
                bundleVersion: bundleVersion,
                templateId: templateId,
                templateRev: templateRev,
                amountPaise: amountPaise,
                direction: direction,
                occurredAt: occurredAt,
                bank: bank,
                accountLast4: accountLast4,
                counterparty: counterparty,
                upiId: upiId,
                reference: reference,
                method: method,
                channel: channel,
                externalId: externalId,
                balancePaise: balancePaise,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SourceEventsTable, SourceEvent>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $SourceEventsTable,
                    SourceEvent
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SourceEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $SourceEventsTable,
      SourceEvent,
      $$SourceEventsTableFilterComposer,
      $$SourceEventsTableOrderingComposer,
      $$SourceEventsTableAnnotationComposer,
      $$SourceEventsTableCreateCompanionBuilder,
      $$SourceEventsTableUpdateCompanionBuilder,
      (
        SourceEvent,
        BaseReferences<_$FincyDatabase, $SourceEventsTable, SourceEvent>,
      ),
      SourceEvent,
      PrefetchHooks Function()
    >;
typedef $$TransactionsTableCreateCompanionBuilder =
    TransactionsCompanion Function({
      Value<int> id,
      required int amountPaise,
      required String direction,
      required String ledgerClass,
      required DateTime occurredAt,
      required String bank,
      Value<String?> accountLast4,
      Value<String?> counterparty,
      Value<String?> upiId,
      Value<String?> reference,
      required String method,
      Value<String?> creditHint,
    });
typedef $$TransactionsTableUpdateCompanionBuilder =
    TransactionsCompanion Function({
      Value<int> id,
      Value<int> amountPaise,
      Value<String> direction,
      Value<String> ledgerClass,
      Value<DateTime> occurredAt,
      Value<String> bank,
      Value<String?> accountLast4,
      Value<String?> counterparty,
      Value<String?> upiId,
      Value<String?> reference,
      Value<String> method,
      Value<String?> creditHint,
    });

class $$TransactionsTableFilterComposer
    extends Composer<_$FincyDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ledgerClass => $composableBuilder(
    column: $table.ledgerClass,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bank => $composableBuilder(
    column: $table.bank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get upiId => $composableBuilder(
    column: $table.upiId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get creditHint => $composableBuilder(
    column: $table.creditHint,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$FincyDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ledgerClass => $composableBuilder(
    column: $table.ledgerClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bank => $composableBuilder(
    column: $table.bank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get upiId => $composableBuilder(
    column: $table.upiId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get method => $composableBuilder(
    column: $table.method,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get creditHint => $composableBuilder(
    column: $table.creditHint,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => column,
  );

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get ledgerClass => $composableBuilder(
    column: $table.ledgerClass,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bank =>
      $composableBuilder(column: $table.bank, builder: (column) => column);

  GeneratedColumn<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterparty => $composableBuilder(
    column: $table.counterparty,
    builder: (column) => column,
  );

  GeneratedColumn<String> get upiId =>
      $composableBuilder(column: $table.upiId, builder: (column) => column);

  GeneratedColumn<String> get reference =>
      $composableBuilder(column: $table.reference, builder: (column) => column);

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumn<String> get creditHint => $composableBuilder(
    column: $table.creditHint,
    builder: (column) => column,
  );
}

class $$TransactionsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $TransactionsTable,
          TxnRow,
          $$TransactionsTableFilterComposer,
          $$TransactionsTableOrderingComposer,
          $$TransactionsTableAnnotationComposer,
          $$TransactionsTableCreateCompanionBuilder,
          $$TransactionsTableUpdateCompanionBuilder,
          (TxnRow, BaseReferences<_$FincyDatabase, $TransactionsTable, TxnRow>),
          TxnRow,
          PrefetchHooks Function()
        > {
  $$TransactionsTableTableManager(_$FincyDatabase db, $TransactionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> amountPaise = const Value.absent(),
                Value<String> direction = const Value.absent(),
                Value<String> ledgerClass = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<String> bank = const Value.absent(),
                Value<String?> accountLast4 = const Value.absent(),
                Value<String?> counterparty = const Value.absent(),
                Value<String?> upiId = const Value.absent(),
                Value<String?> reference = const Value.absent(),
                Value<String> method = const Value.absent(),
                Value<String?> creditHint = const Value.absent(),
              }) => TransactionsCompanion(
                id: id,
                amountPaise: amountPaise,
                direction: direction,
                ledgerClass: ledgerClass,
                occurredAt: occurredAt,
                bank: bank,
                accountLast4: accountLast4,
                counterparty: counterparty,
                upiId: upiId,
                reference: reference,
                method: method,
                creditHint: creditHint,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int amountPaise,
                required String direction,
                required String ledgerClass,
                required DateTime occurredAt,
                required String bank,
                Value<String?> accountLast4 = const Value.absent(),
                Value<String?> counterparty = const Value.absent(),
                Value<String?> upiId = const Value.absent(),
                Value<String?> reference = const Value.absent(),
                required String method,
                Value<String?> creditHint = const Value.absent(),
              }) => TransactionsCompanion.insert(
                id: id,
                amountPaise: amountPaise,
                direction: direction,
                ledgerClass: ledgerClass,
                occurredAt: occurredAt,
                bank: bank,
                accountLast4: accountLast4,
                counterparty: counterparty,
                upiId: upiId,
                reference: reference,
                method: method,
                creditHint: creditHint,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransactionsTable, TxnRow>(table),
                  BaseReferences<_$FincyDatabase, $TransactionsTable, TxnRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $TransactionsTable,
      TxnRow,
      $$TransactionsTableFilterComposer,
      $$TransactionsTableOrderingComposer,
      $$TransactionsTableAnnotationComposer,
      $$TransactionsTableCreateCompanionBuilder,
      $$TransactionsTableUpdateCompanionBuilder,
      (TxnRow, BaseReferences<_$FincyDatabase, $TransactionsTable, TxnRow>),
      TxnRow,
      PrefetchHooks Function()
    >;
typedef $$TxnEventsTableCreateCompanionBuilder =
    TxnEventsCompanion Function({
      required int txnId,
      required int eventId,
      Value<int> rowid,
    });
typedef $$TxnEventsTableUpdateCompanionBuilder =
    TxnEventsCompanion Function({
      Value<int> txnId,
      Value<int> eventId,
      Value<int> rowid,
    });

class $$TxnEventsTableFilterComposer
    extends Composer<_$FincyDatabase, $TxnEventsTable> {
  $$TxnEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TxnEventsTableOrderingComposer
    extends Composer<_$FincyDatabase, $TxnEventsTable> {
  $$TxnEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TxnEventsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $TxnEventsTable> {
  $$TxnEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get txnId =>
      $composableBuilder(column: $table.txnId, builder: (column) => column);

  GeneratedColumn<int> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);
}

class $$TxnEventsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $TxnEventsTable,
          TxnEvent,
          $$TxnEventsTableFilterComposer,
          $$TxnEventsTableOrderingComposer,
          $$TxnEventsTableAnnotationComposer,
          $$TxnEventsTableCreateCompanionBuilder,
          $$TxnEventsTableUpdateCompanionBuilder,
          (
            TxnEvent,
            BaseReferences<_$FincyDatabase, $TxnEventsTable, TxnEvent>,
          ),
          TxnEvent,
          PrefetchHooks Function()
        > {
  $$TxnEventsTableTableManager(_$FincyDatabase db, $TxnEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TxnEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TxnEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TxnEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> txnId = const Value.absent(),
                Value<int> eventId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TxnEventsCompanion(
                txnId: txnId,
                eventId: eventId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int txnId,
                required int eventId,
                Value<int> rowid = const Value.absent(),
              }) => TxnEventsCompanion.insert(
                txnId: txnId,
                eventId: eventId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TxnEventsTable, TxnEvent>(table),
                  BaseReferences<_$FincyDatabase, $TxnEventsTable, TxnEvent>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TxnEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $TxnEventsTable,
      TxnEvent,
      $$TxnEventsTableFilterComposer,
      $$TxnEventsTableOrderingComposer,
      $$TxnEventsTableAnnotationComposer,
      $$TxnEventsTableCreateCompanionBuilder,
      $$TxnEventsTableUpdateCompanionBuilder,
      (TxnEvent, BaseReferences<_$FincyDatabase, $TxnEventsTable, TxnEvent>),
      TxnEvent,
      PrefetchHooks Function()
    >;
typedef $$IngestStatsTableCreateCompanionBuilder =
    IngestStatsCompanion Function({
      required String kind,
      required int count,
      Value<int> rowid,
    });
typedef $$IngestStatsTableUpdateCompanionBuilder =
    IngestStatsCompanion Function({
      Value<String> kind,
      Value<int> count,
      Value<int> rowid,
    });

class $$IngestStatsTableFilterComposer
    extends Composer<_$FincyDatabase, $IngestStatsTable> {
  $$IngestStatsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );
}

class $$IngestStatsTableOrderingComposer
    extends Composer<_$FincyDatabase, $IngestStatsTable> {
  $$IngestStatsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$IngestStatsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $IngestStatsTable> {
  $$IngestStatsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);
}

class $$IngestStatsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $IngestStatsTable,
          IngestStat,
          $$IngestStatsTableFilterComposer,
          $$IngestStatsTableOrderingComposer,
          $$IngestStatsTableAnnotationComposer,
          $$IngestStatsTableCreateCompanionBuilder,
          $$IngestStatsTableUpdateCompanionBuilder,
          (
            IngestStat,
            BaseReferences<_$FincyDatabase, $IngestStatsTable, IngestStat>,
          ),
          IngestStat,
          PrefetchHooks Function()
        > {
  $$IngestStatsTableTableManager(_$FincyDatabase db, $IngestStatsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$IngestStatsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$IngestStatsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$IngestStatsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> kind = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) =>
                  IngestStatsCompanion(kind: kind, count: count, rowid: rowid),
          createCompanionCallback:
              ({
                required String kind,
                required int count,
                Value<int> rowid = const Value.absent(),
              }) => IngestStatsCompanion.insert(
                kind: kind,
                count: count,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$IngestStatsTable, IngestStat>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $IngestStatsTable,
                    IngestStat
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$IngestStatsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $IngestStatsTable,
      IngestStat,
      $$IngestStatsTableFilterComposer,
      $$IngestStatsTableOrderingComposer,
      $$IngestStatsTableAnnotationComposer,
      $$IngestStatsTableCreateCompanionBuilder,
      $$IngestStatsTableUpdateCompanionBuilder,
      (
        IngestStat,
        BaseReferences<_$FincyDatabase, $IngestStatsTable, IngestStat>,
      ),
      IngestStat,
      PrefetchHooks Function()
    >;
typedef $$CursorsTableCreateCompanionBuilder =
    CursorsCompanion Function({
      required String name,
      required int value,
      Value<int> rowid,
    });
typedef $$CursorsTableUpdateCompanionBuilder =
    CursorsCompanion Function({
      Value<String> name,
      Value<int> value,
      Value<int> rowid,
    });

class $$CursorsTableFilterComposer
    extends Composer<_$FincyDatabase, $CursorsTable> {
  $$CursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CursorsTableOrderingComposer
    extends Composer<_$FincyDatabase, $CursorsTable> {
  $$CursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CursorsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $CursorsTable> {
  $$CursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$CursorsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $CursorsTable,
          Cursor,
          $$CursorsTableFilterComposer,
          $$CursorsTableOrderingComposer,
          $$CursorsTableAnnotationComposer,
          $$CursorsTableCreateCompanionBuilder,
          $$CursorsTableUpdateCompanionBuilder,
          (Cursor, BaseReferences<_$FincyDatabase, $CursorsTable, Cursor>),
          Cursor,
          PrefetchHooks Function()
        > {
  $$CursorsTableTableManager(_$FincyDatabase db, $CursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<int> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CursorsCompanion(name: name, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String name,
                required int value,
                Value<int> rowid = const Value.absent(),
              }) => CursorsCompanion.insert(
                name: name,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CursorsTable, Cursor>(table),
                  BaseReferences<_$FincyDatabase, $CursorsTable, Cursor>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $CursorsTable,
      Cursor,
      $$CursorsTableFilterComposer,
      $$CursorsTableOrderingComposer,
      $$CursorsTableAnnotationComposer,
      $$CursorsTableCreateCompanionBuilder,
      $$CursorsTableUpdateCompanionBuilder,
      (Cursor, BaseReferences<_$FincyDatabase, $CursorsTable, Cursor>),
      Cursor,
      PrefetchHooks Function()
    >;
typedef $$BudgetsTableCreateCompanionBuilder =
    BudgetsCompanion Function({
      required String category,
      required int monthlyPaise,
      Value<int> rowid,
    });
typedef $$BudgetsTableUpdateCompanionBuilder =
    BudgetsCompanion Function({
      Value<String> category,
      Value<int> monthlyPaise,
      Value<int> rowid,
    });

class $$BudgetsTableFilterComposer
    extends Composer<_$FincyDatabase, $BudgetsTable> {
  $$BudgetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get monthlyPaise => $composableBuilder(
    column: $table.monthlyPaise,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BudgetsTableOrderingComposer
    extends Composer<_$FincyDatabase, $BudgetsTable> {
  $$BudgetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get monthlyPaise => $composableBuilder(
    column: $table.monthlyPaise,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BudgetsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $BudgetsTable> {
  $$BudgetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get monthlyPaise => $composableBuilder(
    column: $table.monthlyPaise,
    builder: (column) => column,
  );
}

class $$BudgetsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $BudgetsTable,
          BudgetRow,
          $$BudgetsTableFilterComposer,
          $$BudgetsTableOrderingComposer,
          $$BudgetsTableAnnotationComposer,
          $$BudgetsTableCreateCompanionBuilder,
          $$BudgetsTableUpdateCompanionBuilder,
          (
            BudgetRow,
            BaseReferences<_$FincyDatabase, $BudgetsTable, BudgetRow>,
          ),
          BudgetRow,
          PrefetchHooks Function()
        > {
  $$BudgetsTableTableManager(_$FincyDatabase db, $BudgetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BudgetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BudgetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BudgetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> category = const Value.absent(),
                Value<int> monthlyPaise = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BudgetsCompanion(
                category: category,
                monthlyPaise: monthlyPaise,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String category,
                required int monthlyPaise,
                Value<int> rowid = const Value.absent(),
              }) => BudgetsCompanion.insert(
                category: category,
                monthlyPaise: monthlyPaise,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BudgetsTable, BudgetRow>(table),
                  BaseReferences<_$FincyDatabase, $BudgetsTable, BudgetRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BudgetsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $BudgetsTable,
      BudgetRow,
      $$BudgetsTableFilterComposer,
      $$BudgetsTableOrderingComposer,
      $$BudgetsTableAnnotationComposer,
      $$BudgetsTableCreateCompanionBuilder,
      $$BudgetsTableUpdateCompanionBuilder,
      (BudgetRow, BaseReferences<_$FincyDatabase, $BudgetsTable, BudgetRow>),
      BudgetRow,
      PrefetchHooks Function()
    >;
typedef $$CategoryRulesTableCreateCompanionBuilder =
    CategoryRulesCompanion Function({
      required String pattern,
      required String category,
      required String source,
      Value<String?> subcategory,
      Value<int> rowid,
    });
typedef $$CategoryRulesTableUpdateCompanionBuilder =
    CategoryRulesCompanion Function({
      Value<String> pattern,
      Value<String> category,
      Value<String> source,
      Value<String?> subcategory,
      Value<int> rowid,
    });

class $$CategoryRulesTableFilterComposer
    extends Composer<_$FincyDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoryRulesTableOrderingComposer
    extends Composer<_$FincyDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoryRulesTableAnnotationComposer
    extends Composer<_$FincyDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => column,
  );
}

class $$CategoryRulesTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $CategoryRulesTable,
          RuleRow,
          $$CategoryRulesTableFilterComposer,
          $$CategoryRulesTableOrderingComposer,
          $$CategoryRulesTableAnnotationComposer,
          $$CategoryRulesTableCreateCompanionBuilder,
          $$CategoryRulesTableUpdateCompanionBuilder,
          (
            RuleRow,
            BaseReferences<_$FincyDatabase, $CategoryRulesTable, RuleRow>,
          ),
          RuleRow,
          PrefetchHooks Function()
        > {
  $$CategoryRulesTableTableManager(
    _$FincyDatabase db,
    $CategoryRulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pattern = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> subcategory = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion(
                pattern: pattern,
                category: category,
                source: source,
                subcategory: subcategory,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pattern,
                required String category,
                required String source,
                Value<String?> subcategory = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion.insert(
                pattern: pattern,
                category: category,
                source: source,
                subcategory: subcategory,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoryRulesTable, RuleRow>(table),
                  BaseReferences<_$FincyDatabase, $CategoryRulesTable, RuleRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoryRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $CategoryRulesTable,
      RuleRow,
      $$CategoryRulesTableFilterComposer,
      $$CategoryRulesTableOrderingComposer,
      $$CategoryRulesTableAnnotationComposer,
      $$CategoryRulesTableCreateCompanionBuilder,
      $$CategoryRulesTableUpdateCompanionBuilder,
      (RuleRow, BaseReferences<_$FincyDatabase, $CategoryRulesTable, RuleRow>),
      RuleRow,
      PrefetchHooks Function()
    >;
typedef $$TxnClassificationTableCreateCompanionBuilder =
    TxnClassificationCompanion Function({
      Value<int> txnId,
      required String ledgerClass,
      required String category,
      required String categorySource,
      Value<String?> merchantId,
      Value<String?> patternId,
      Value<String?> transferKind,
      Value<int?> linkedTxnId,
      required bool unsure,
      Value<int?> groupId,
      Value<String?> groupRole,
      Value<int?> effectiveAmountPaise,
      Value<String?> effectiveDirection,
      Value<String?> subcategory,
    });
typedef $$TxnClassificationTableUpdateCompanionBuilder =
    TxnClassificationCompanion Function({
      Value<int> txnId,
      Value<String> ledgerClass,
      Value<String> category,
      Value<String> categorySource,
      Value<String?> merchantId,
      Value<String?> patternId,
      Value<String?> transferKind,
      Value<int?> linkedTxnId,
      Value<bool> unsure,
      Value<int?> groupId,
      Value<String?> groupRole,
      Value<int?> effectiveAmountPaise,
      Value<String?> effectiveDirection,
      Value<String?> subcategory,
    });

class $$TxnClassificationTableFilterComposer
    extends Composer<_$FincyDatabase, $TxnClassificationTable> {
  $$TxnClassificationTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ledgerClass => $composableBuilder(
    column: $table.ledgerClass,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categorySource => $composableBuilder(
    column: $table.categorySource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get merchantId => $composableBuilder(
    column: $table.merchantId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get patternId => $composableBuilder(
    column: $table.patternId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transferKind => $composableBuilder(
    column: $table.transferKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get linkedTxnId => $composableBuilder(
    column: $table.linkedTxnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get unsure => $composableBuilder(
    column: $table.unsure,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupRole => $composableBuilder(
    column: $table.groupRole,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get effectiveAmountPaise => $composableBuilder(
    column: $table.effectiveAmountPaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get effectiveDirection => $composableBuilder(
    column: $table.effectiveDirection,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TxnClassificationTableOrderingComposer
    extends Composer<_$FincyDatabase, $TxnClassificationTable> {
  $$TxnClassificationTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ledgerClass => $composableBuilder(
    column: $table.ledgerClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categorySource => $composableBuilder(
    column: $table.categorySource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get merchantId => $composableBuilder(
    column: $table.merchantId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get patternId => $composableBuilder(
    column: $table.patternId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transferKind => $composableBuilder(
    column: $table.transferKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get linkedTxnId => $composableBuilder(
    column: $table.linkedTxnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get unsure => $composableBuilder(
    column: $table.unsure,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupRole => $composableBuilder(
    column: $table.groupRole,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get effectiveAmountPaise => $composableBuilder(
    column: $table.effectiveAmountPaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveDirection => $composableBuilder(
    column: $table.effectiveDirection,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TxnClassificationTableAnnotationComposer
    extends Composer<_$FincyDatabase, $TxnClassificationTable> {
  $$TxnClassificationTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get txnId =>
      $composableBuilder(column: $table.txnId, builder: (column) => column);

  GeneratedColumn<String> get ledgerClass => $composableBuilder(
    column: $table.ledgerClass,
    builder: (column) => column,
  );

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get categorySource => $composableBuilder(
    column: $table.categorySource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get merchantId => $composableBuilder(
    column: $table.merchantId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get patternId =>
      $composableBuilder(column: $table.patternId, builder: (column) => column);

  GeneratedColumn<String> get transferKind => $composableBuilder(
    column: $table.transferKind,
    builder: (column) => column,
  );

  GeneratedColumn<int> get linkedTxnId => $composableBuilder(
    column: $table.linkedTxnId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get unsure =>
      $composableBuilder(column: $table.unsure, builder: (column) => column);

  GeneratedColumn<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get groupRole =>
      $composableBuilder(column: $table.groupRole, builder: (column) => column);

  GeneratedColumn<int> get effectiveAmountPaise => $composableBuilder(
    column: $table.effectiveAmountPaise,
    builder: (column) => column,
  );

  GeneratedColumn<String> get effectiveDirection => $composableBuilder(
    column: $table.effectiveDirection,
    builder: (column) => column,
  );

  GeneratedColumn<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => column,
  );
}

class $$TxnClassificationTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $TxnClassificationTable,
          ClassRow,
          $$TxnClassificationTableFilterComposer,
          $$TxnClassificationTableOrderingComposer,
          $$TxnClassificationTableAnnotationComposer,
          $$TxnClassificationTableCreateCompanionBuilder,
          $$TxnClassificationTableUpdateCompanionBuilder,
          (
            ClassRow,
            BaseReferences<_$FincyDatabase, $TxnClassificationTable, ClassRow>,
          ),
          ClassRow,
          PrefetchHooks Function()
        > {
  $$TxnClassificationTableTableManager(
    _$FincyDatabase db,
    $TxnClassificationTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TxnClassificationTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TxnClassificationTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TxnClassificationTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> txnId = const Value.absent(),
                Value<String> ledgerClass = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> categorySource = const Value.absent(),
                Value<String?> merchantId = const Value.absent(),
                Value<String?> patternId = const Value.absent(),
                Value<String?> transferKind = const Value.absent(),
                Value<int?> linkedTxnId = const Value.absent(),
                Value<bool> unsure = const Value.absent(),
                Value<int?> groupId = const Value.absent(),
                Value<String?> groupRole = const Value.absent(),
                Value<int?> effectiveAmountPaise = const Value.absent(),
                Value<String?> effectiveDirection = const Value.absent(),
                Value<String?> subcategory = const Value.absent(),
              }) => TxnClassificationCompanion(
                txnId: txnId,
                ledgerClass: ledgerClass,
                category: category,
                categorySource: categorySource,
                merchantId: merchantId,
                patternId: patternId,
                transferKind: transferKind,
                linkedTxnId: linkedTxnId,
                unsure: unsure,
                groupId: groupId,
                groupRole: groupRole,
                effectiveAmountPaise: effectiveAmountPaise,
                effectiveDirection: effectiveDirection,
                subcategory: subcategory,
              ),
          createCompanionCallback:
              ({
                Value<int> txnId = const Value.absent(),
                required String ledgerClass,
                required String category,
                required String categorySource,
                Value<String?> merchantId = const Value.absent(),
                Value<String?> patternId = const Value.absent(),
                Value<String?> transferKind = const Value.absent(),
                Value<int?> linkedTxnId = const Value.absent(),
                required bool unsure,
                Value<int?> groupId = const Value.absent(),
                Value<String?> groupRole = const Value.absent(),
                Value<int?> effectiveAmountPaise = const Value.absent(),
                Value<String?> effectiveDirection = const Value.absent(),
                Value<String?> subcategory = const Value.absent(),
              }) => TxnClassificationCompanion.insert(
                txnId: txnId,
                ledgerClass: ledgerClass,
                category: category,
                categorySource: categorySource,
                merchantId: merchantId,
                patternId: patternId,
                transferKind: transferKind,
                linkedTxnId: linkedTxnId,
                unsure: unsure,
                groupId: groupId,
                groupRole: groupRole,
                effectiveAmountPaise: effectiveAmountPaise,
                effectiveDirection: effectiveDirection,
                subcategory: subcategory,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TxnClassificationTable, ClassRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $TxnClassificationTable,
                    ClassRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TxnClassificationTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $TxnClassificationTable,
      ClassRow,
      $$TxnClassificationTableFilterComposer,
      $$TxnClassificationTableOrderingComposer,
      $$TxnClassificationTableAnnotationComposer,
      $$TxnClassificationTableCreateCompanionBuilder,
      $$TxnClassificationTableUpdateCompanionBuilder,
      (
        ClassRow,
        BaseReferences<_$FincyDatabase, $TxnClassificationTable, ClassRow>,
      ),
      ClassRow,
      PrefetchHooks Function()
    >;
typedef $$UserDecisionsTableCreateCompanionBuilder =
    UserDecisionsCompanion Function({
      required int txnId,
      required String kind,
      required String value,
      required DateTime decidedAt,
      Value<String?> subcategory,
      Value<int> rowid,
    });
typedef $$UserDecisionsTableUpdateCompanionBuilder =
    UserDecisionsCompanion Function({
      Value<int> txnId,
      Value<String> kind,
      Value<String> value,
      Value<DateTime> decidedAt,
      Value<String?> subcategory,
      Value<int> rowid,
    });

class $$UserDecisionsTableFilterComposer
    extends Composer<_$FincyDatabase, $UserDecisionsTable> {
  $$UserDecisionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get decidedAt => $composableBuilder(
    column: $table.decidedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserDecisionsTableOrderingComposer
    extends Composer<_$FincyDatabase, $UserDecisionsTable> {
  $$UserDecisionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get decidedAt => $composableBuilder(
    column: $table.decidedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserDecisionsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $UserDecisionsTable> {
  $$UserDecisionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get txnId =>
      $composableBuilder(column: $table.txnId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<DateTime> get decidedAt =>
      $composableBuilder(column: $table.decidedAt, builder: (column) => column);

  GeneratedColumn<String> get subcategory => $composableBuilder(
    column: $table.subcategory,
    builder: (column) => column,
  );
}

class $$UserDecisionsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $UserDecisionsTable,
          DecisionRow,
          $$UserDecisionsTableFilterComposer,
          $$UserDecisionsTableOrderingComposer,
          $$UserDecisionsTableAnnotationComposer,
          $$UserDecisionsTableCreateCompanionBuilder,
          $$UserDecisionsTableUpdateCompanionBuilder,
          (
            DecisionRow,
            BaseReferences<_$FincyDatabase, $UserDecisionsTable, DecisionRow>,
          ),
          DecisionRow,
          PrefetchHooks Function()
        > {
  $$UserDecisionsTableTableManager(
    _$FincyDatabase db,
    $UserDecisionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserDecisionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserDecisionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserDecisionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> txnId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> decidedAt = const Value.absent(),
                Value<String?> subcategory = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserDecisionsCompanion(
                txnId: txnId,
                kind: kind,
                value: value,
                decidedAt: decidedAt,
                subcategory: subcategory,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int txnId,
                required String kind,
                required String value,
                required DateTime decidedAt,
                Value<String?> subcategory = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserDecisionsCompanion.insert(
                txnId: txnId,
                kind: kind,
                value: value,
                decidedAt: decidedAt,
                subcategory: subcategory,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserDecisionsTable, DecisionRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $UserDecisionsTable,
                    DecisionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserDecisionsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $UserDecisionsTable,
      DecisionRow,
      $$UserDecisionsTableFilterComposer,
      $$UserDecisionsTableOrderingComposer,
      $$UserDecisionsTableAnnotationComposer,
      $$UserDecisionsTableCreateCompanionBuilder,
      $$UserDecisionsTableUpdateCompanionBuilder,
      (
        DecisionRow,
        BaseReferences<_$FincyDatabase, $UserDecisionsTable, DecisionRow>,
      ),
      DecisionRow,
      PrefetchHooks Function()
    >;
typedef $$PatternCandidatesTableCreateCompanionBuilder =
    PatternCandidatesCompanion Function({
      required String id,
      required String kind,
      Value<String?> ruleJson,
      Value<String?> category,
      required String status,
      required int evidence,
      required String factsJson,
      Value<DateTime?> dismissedAt,
      Value<int?> dismissedEvidence,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$PatternCandidatesTableUpdateCompanionBuilder =
    PatternCandidatesCompanion Function({
      Value<String> id,
      Value<String> kind,
      Value<String?> ruleJson,
      Value<String?> category,
      Value<String> status,
      Value<int> evidence,
      Value<String> factsJson,
      Value<DateTime?> dismissedAt,
      Value<int?> dismissedEvidence,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$PatternCandidatesTableFilterComposer
    extends Composer<_$FincyDatabase, $PatternCandidatesTable> {
  $$PatternCandidatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleJson => $composableBuilder(
    column: $table.ruleJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get evidence => $composableBuilder(
    column: $table.evidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get factsJson => $composableBuilder(
    column: $table.factsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dismissedAt => $composableBuilder(
    column: $table.dismissedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dismissedEvidence => $composableBuilder(
    column: $table.dismissedEvidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PatternCandidatesTableOrderingComposer
    extends Composer<_$FincyDatabase, $PatternCandidatesTable> {
  $$PatternCandidatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleJson => $composableBuilder(
    column: $table.ruleJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get evidence => $composableBuilder(
    column: $table.evidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get factsJson => $composableBuilder(
    column: $table.factsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dismissedAt => $composableBuilder(
    column: $table.dismissedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dismissedEvidence => $composableBuilder(
    column: $table.dismissedEvidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PatternCandidatesTableAnnotationComposer
    extends Composer<_$FincyDatabase, $PatternCandidatesTable> {
  $$PatternCandidatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get ruleJson =>
      $composableBuilder(column: $table.ruleJson, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get evidence =>
      $composableBuilder(column: $table.evidence, builder: (column) => column);

  GeneratedColumn<String> get factsJson =>
      $composableBuilder(column: $table.factsJson, builder: (column) => column);

  GeneratedColumn<DateTime> get dismissedAt => $composableBuilder(
    column: $table.dismissedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dismissedEvidence => $composableBuilder(
    column: $table.dismissedEvidence,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PatternCandidatesTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $PatternCandidatesTable,
          PatternRow,
          $$PatternCandidatesTableFilterComposer,
          $$PatternCandidatesTableOrderingComposer,
          $$PatternCandidatesTableAnnotationComposer,
          $$PatternCandidatesTableCreateCompanionBuilder,
          $$PatternCandidatesTableUpdateCompanionBuilder,
          (
            PatternRow,
            BaseReferences<
              _$FincyDatabase,
              $PatternCandidatesTable,
              PatternRow
            >,
          ),
          PatternRow,
          PrefetchHooks Function()
        > {
  $$PatternCandidatesTableTableManager(
    _$FincyDatabase db,
    $PatternCandidatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PatternCandidatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PatternCandidatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PatternCandidatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> ruleJson = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> evidence = const Value.absent(),
                Value<String> factsJson = const Value.absent(),
                Value<DateTime?> dismissedAt = const Value.absent(),
                Value<int?> dismissedEvidence = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PatternCandidatesCompanion(
                id: id,
                kind: kind,
                ruleJson: ruleJson,
                category: category,
                status: status,
                evidence: evidence,
                factsJson: factsJson,
                dismissedAt: dismissedAt,
                dismissedEvidence: dismissedEvidence,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                Value<String?> ruleJson = const Value.absent(),
                Value<String?> category = const Value.absent(),
                required String status,
                required int evidence,
                required String factsJson,
                Value<DateTime?> dismissedAt = const Value.absent(),
                Value<int?> dismissedEvidence = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PatternCandidatesCompanion.insert(
                id: id,
                kind: kind,
                ruleJson: ruleJson,
                category: category,
                status: status,
                evidence: evidence,
                factsJson: factsJson,
                dismissedAt: dismissedAt,
                dismissedEvidence: dismissedEvidence,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PatternCandidatesTable, PatternRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $PatternCandidatesTable,
                    PatternRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PatternCandidatesTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $PatternCandidatesTable,
      PatternRow,
      $$PatternCandidatesTableFilterComposer,
      $$PatternCandidatesTableOrderingComposer,
      $$PatternCandidatesTableAnnotationComposer,
      $$PatternCandidatesTableCreateCompanionBuilder,
      $$PatternCandidatesTableUpdateCompanionBuilder,
      (
        PatternRow,
        BaseReferences<_$FincyDatabase, $PatternCandidatesTable, PatternRow>,
      ),
      PatternRow,
      PrefetchHooks Function()
    >;
typedef $$ScanIntentsTableCreateCompanionBuilder =
    ScanIntentsCompanion Function({
      Value<int> id,
      required String pa,
      Value<String?> pn,
      Value<String?> mc,
      Value<int?> amountPaise,
      required DateTime scannedAt,
      Value<int?> matchedTxnId,
    });
typedef $$ScanIntentsTableUpdateCompanionBuilder =
    ScanIntentsCompanion Function({
      Value<int> id,
      Value<String> pa,
      Value<String?> pn,
      Value<String?> mc,
      Value<int?> amountPaise,
      Value<DateTime> scannedAt,
      Value<int?> matchedTxnId,
    });

class $$ScanIntentsTableFilterComposer
    extends Composer<_$FincyDatabase, $ScanIntentsTable> {
  $$ScanIntentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pa => $composableBuilder(
    column: $table.pa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pn => $composableBuilder(
    column: $table.pn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mc => $composableBuilder(
    column: $table.mc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scannedAt => $composableBuilder(
    column: $table.scannedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get matchedTxnId => $composableBuilder(
    column: $table.matchedTxnId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScanIntentsTableOrderingComposer
    extends Composer<_$FincyDatabase, $ScanIntentsTable> {
  $$ScanIntentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pa => $composableBuilder(
    column: $table.pa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pn => $composableBuilder(
    column: $table.pn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mc => $composableBuilder(
    column: $table.mc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scannedAt => $composableBuilder(
    column: $table.scannedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get matchedTxnId => $composableBuilder(
    column: $table.matchedTxnId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScanIntentsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $ScanIntentsTable> {
  $$ScanIntentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pa =>
      $composableBuilder(column: $table.pa, builder: (column) => column);

  GeneratedColumn<String> get pn =>
      $composableBuilder(column: $table.pn, builder: (column) => column);

  GeneratedColumn<String> get mc =>
      $composableBuilder(column: $table.mc, builder: (column) => column);

  GeneratedColumn<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get scannedAt =>
      $composableBuilder(column: $table.scannedAt, builder: (column) => column);

  GeneratedColumn<int> get matchedTxnId => $composableBuilder(
    column: $table.matchedTxnId,
    builder: (column) => column,
  );
}

class $$ScanIntentsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $ScanIntentsTable,
          ScanRow,
          $$ScanIntentsTableFilterComposer,
          $$ScanIntentsTableOrderingComposer,
          $$ScanIntentsTableAnnotationComposer,
          $$ScanIntentsTableCreateCompanionBuilder,
          $$ScanIntentsTableUpdateCompanionBuilder,
          (
            ScanRow,
            BaseReferences<_$FincyDatabase, $ScanIntentsTable, ScanRow>,
          ),
          ScanRow,
          PrefetchHooks Function()
        > {
  $$ScanIntentsTableTableManager(_$FincyDatabase db, $ScanIntentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScanIntentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScanIntentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScanIntentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> pa = const Value.absent(),
                Value<String?> pn = const Value.absent(),
                Value<String?> mc = const Value.absent(),
                Value<int?> amountPaise = const Value.absent(),
                Value<DateTime> scannedAt = const Value.absent(),
                Value<int?> matchedTxnId = const Value.absent(),
              }) => ScanIntentsCompanion(
                id: id,
                pa: pa,
                pn: pn,
                mc: mc,
                amountPaise: amountPaise,
                scannedAt: scannedAt,
                matchedTxnId: matchedTxnId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String pa,
                Value<String?> pn = const Value.absent(),
                Value<String?> mc = const Value.absent(),
                Value<int?> amountPaise = const Value.absent(),
                required DateTime scannedAt,
                Value<int?> matchedTxnId = const Value.absent(),
              }) => ScanIntentsCompanion.insert(
                id: id,
                pa: pa,
                pn: pn,
                mc: mc,
                amountPaise: amountPaise,
                scannedAt: scannedAt,
                matchedTxnId: matchedTxnId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScanIntentsTable, ScanRow>(table),
                  BaseReferences<_$FincyDatabase, $ScanIntentsTable, ScanRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScanIntentsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $ScanIntentsTable,
      ScanRow,
      $$ScanIntentsTableFilterComposer,
      $$ScanIntentsTableOrderingComposer,
      $$ScanIntentsTableAnnotationComposer,
      $$ScanIntentsTableCreateCompanionBuilder,
      $$ScanIntentsTableUpdateCompanionBuilder,
      (ScanRow, BaseReferences<_$FincyDatabase, $ScanIntentsTable, ScanRow>),
      ScanRow,
      PrefetchHooks Function()
    >;
typedef $$TipDismissalsTableCreateCompanionBuilder =
    TipDismissalsCompanion Function({
      required String id,
      required DateTime dismissedAt,
      Value<int> rowid,
    });
typedef $$TipDismissalsTableUpdateCompanionBuilder =
    TipDismissalsCompanion Function({
      Value<String> id,
      Value<DateTime> dismissedAt,
      Value<int> rowid,
    });

class $$TipDismissalsTableFilterComposer
    extends Composer<_$FincyDatabase, $TipDismissalsTable> {
  $$TipDismissalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dismissedAt => $composableBuilder(
    column: $table.dismissedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TipDismissalsTableOrderingComposer
    extends Composer<_$FincyDatabase, $TipDismissalsTable> {
  $$TipDismissalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dismissedAt => $composableBuilder(
    column: $table.dismissedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TipDismissalsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $TipDismissalsTable> {
  $$TipDismissalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get dismissedAt => $composableBuilder(
    column: $table.dismissedAt,
    builder: (column) => column,
  );
}

class $$TipDismissalsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $TipDismissalsTable,
          TipDismissalRow,
          $$TipDismissalsTableFilterComposer,
          $$TipDismissalsTableOrderingComposer,
          $$TipDismissalsTableAnnotationComposer,
          $$TipDismissalsTableCreateCompanionBuilder,
          $$TipDismissalsTableUpdateCompanionBuilder,
          (
            TipDismissalRow,
            BaseReferences<
              _$FincyDatabase,
              $TipDismissalsTable,
              TipDismissalRow
            >,
          ),
          TipDismissalRow,
          PrefetchHooks Function()
        > {
  $$TipDismissalsTableTableManager(
    _$FincyDatabase db,
    $TipDismissalsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TipDismissalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TipDismissalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TipDismissalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> dismissedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TipDismissalsCompanion(
                id: id,
                dismissedAt: dismissedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime dismissedAt,
                Value<int> rowid = const Value.absent(),
              }) => TipDismissalsCompanion.insert(
                id: id,
                dismissedAt: dismissedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TipDismissalsTable, TipDismissalRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $TipDismissalsTable,
                    TipDismissalRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TipDismissalsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $TipDismissalsTable,
      TipDismissalRow,
      $$TipDismissalsTableFilterComposer,
      $$TipDismissalsTableOrderingComposer,
      $$TipDismissalsTableAnnotationComposer,
      $$TipDismissalsTableCreateCompanionBuilder,
      $$TipDismissalsTableUpdateCompanionBuilder,
      (
        TipDismissalRow,
        BaseReferences<_$FincyDatabase, $TipDismissalsTable, TipDismissalRow>,
      ),
      TipDismissalRow,
      PrefetchHooks Function()
    >;
typedef $$EmailSendersTableCreateCompanionBuilder =
    EmailSendersCompanion Function({
      required String address,
      Value<String?> bankId,
      required DateTime addedAt,
      Value<int> rowid,
    });
typedef $$EmailSendersTableUpdateCompanionBuilder =
    EmailSendersCompanion Function({
      Value<String> address,
      Value<String?> bankId,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$EmailSendersTableFilterComposer
    extends Composer<_$FincyDatabase, $EmailSendersTable> {
  $$EmailSendersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bankId => $composableBuilder(
    column: $table.bankId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EmailSendersTableOrderingComposer
    extends Composer<_$FincyDatabase, $EmailSendersTable> {
  $$EmailSendersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bankId => $composableBuilder(
    column: $table.bankId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EmailSendersTableAnnotationComposer
    extends Composer<_$FincyDatabase, $EmailSendersTable> {
  $$EmailSendersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<String> get bankId =>
      $composableBuilder(column: $table.bankId, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$EmailSendersTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $EmailSendersTable,
          EmailSenderRow,
          $$EmailSendersTableFilterComposer,
          $$EmailSendersTableOrderingComposer,
          $$EmailSendersTableAnnotationComposer,
          $$EmailSendersTableCreateCompanionBuilder,
          $$EmailSendersTableUpdateCompanionBuilder,
          (
            EmailSenderRow,
            BaseReferences<_$FincyDatabase, $EmailSendersTable, EmailSenderRow>,
          ),
          EmailSenderRow,
          PrefetchHooks Function()
        > {
  $$EmailSendersTableTableManager(_$FincyDatabase db, $EmailSendersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EmailSendersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EmailSendersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EmailSendersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> address = const Value.absent(),
                Value<String?> bankId = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EmailSendersCompanion(
                address: address,
                bankId: bankId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String address,
                Value<String?> bankId = const Value.absent(),
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => EmailSendersCompanion.insert(
                address: address,
                bankId: bankId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EmailSendersTable, EmailSenderRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $EmailSendersTable,
                    EmailSenderRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EmailSendersTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $EmailSendersTable,
      EmailSenderRow,
      $$EmailSendersTableFilterComposer,
      $$EmailSendersTableOrderingComposer,
      $$EmailSendersTableAnnotationComposer,
      $$EmailSendersTableCreateCompanionBuilder,
      $$EmailSendersTableUpdateCompanionBuilder,
      (
        EmailSenderRow,
        BaseReferences<_$FincyDatabase, $EmailSendersTable, EmailSenderRow>,
      ),
      EmailSenderRow,
      PrefetchHooks Function()
    >;
typedef $$TxnGroupsTableCreateCompanionBuilder =
    TxnGroupsCompanion Function({
      Value<int> id,
      required String memberKey,
      required String status,
      required DateTime createdAt,
      Value<DateTime?> decidedAt,
    });
typedef $$TxnGroupsTableUpdateCompanionBuilder =
    TxnGroupsCompanion Function({
      Value<int> id,
      Value<String> memberKey,
      Value<String> status,
      Value<DateTime> createdAt,
      Value<DateTime?> decidedAt,
    });

class $$TxnGroupsTableFilterComposer
    extends Composer<_$FincyDatabase, $TxnGroupsTable> {
  $$TxnGroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get memberKey => $composableBuilder(
    column: $table.memberKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get decidedAt => $composableBuilder(
    column: $table.decidedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TxnGroupsTableOrderingComposer
    extends Composer<_$FincyDatabase, $TxnGroupsTable> {
  $$TxnGroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get memberKey => $composableBuilder(
    column: $table.memberKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get decidedAt => $composableBuilder(
    column: $table.decidedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TxnGroupsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $TxnGroupsTable> {
  $$TxnGroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get memberKey =>
      $composableBuilder(column: $table.memberKey, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get decidedAt =>
      $composableBuilder(column: $table.decidedAt, builder: (column) => column);
}

class $$TxnGroupsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $TxnGroupsTable,
          GroupRow,
          $$TxnGroupsTableFilterComposer,
          $$TxnGroupsTableOrderingComposer,
          $$TxnGroupsTableAnnotationComposer,
          $$TxnGroupsTableCreateCompanionBuilder,
          $$TxnGroupsTableUpdateCompanionBuilder,
          (
            GroupRow,
            BaseReferences<_$FincyDatabase, $TxnGroupsTable, GroupRow>,
          ),
          GroupRow,
          PrefetchHooks Function()
        > {
  $$TxnGroupsTableTableManager(_$FincyDatabase db, $TxnGroupsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TxnGroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TxnGroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TxnGroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> memberKey = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> decidedAt = const Value.absent(),
              }) => TxnGroupsCompanion(
                id: id,
                memberKey: memberKey,
                status: status,
                createdAt: createdAt,
                decidedAt: decidedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String memberKey,
                required String status,
                required DateTime createdAt,
                Value<DateTime?> decidedAt = const Value.absent(),
              }) => TxnGroupsCompanion.insert(
                id: id,
                memberKey: memberKey,
                status: status,
                createdAt: createdAt,
                decidedAt: decidedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TxnGroupsTable, GroupRow>(table),
                  BaseReferences<_$FincyDatabase, $TxnGroupsTable, GroupRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TxnGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $TxnGroupsTable,
      GroupRow,
      $$TxnGroupsTableFilterComposer,
      $$TxnGroupsTableOrderingComposer,
      $$TxnGroupsTableAnnotationComposer,
      $$TxnGroupsTableCreateCompanionBuilder,
      $$TxnGroupsTableUpdateCompanionBuilder,
      (GroupRow, BaseReferences<_$FincyDatabase, $TxnGroupsTable, GroupRow>),
      GroupRow,
      PrefetchHooks Function()
    >;
typedef $$TxnGroupMembersTableCreateCompanionBuilder =
    TxnGroupMembersCompanion Function({
      required int groupId,
      required int txnId,
      Value<int> rowid,
    });
typedef $$TxnGroupMembersTableUpdateCompanionBuilder =
    TxnGroupMembersCompanion Function({
      Value<int> groupId,
      Value<int> txnId,
      Value<int> rowid,
    });

class $$TxnGroupMembersTableFilterComposer
    extends Composer<_$FincyDatabase, $TxnGroupMembersTable> {
  $$TxnGroupMembersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TxnGroupMembersTableOrderingComposer
    extends Composer<_$FincyDatabase, $TxnGroupMembersTable> {
  $$TxnGroupMembersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TxnGroupMembersTableAnnotationComposer
    extends Composer<_$FincyDatabase, $TxnGroupMembersTable> {
  $$TxnGroupMembersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<int> get txnId =>
      $composableBuilder(column: $table.txnId, builder: (column) => column);
}

class $$TxnGroupMembersTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $TxnGroupMembersTable,
          TxnGroupMember,
          $$TxnGroupMembersTableFilterComposer,
          $$TxnGroupMembersTableOrderingComposer,
          $$TxnGroupMembersTableAnnotationComposer,
          $$TxnGroupMembersTableCreateCompanionBuilder,
          $$TxnGroupMembersTableUpdateCompanionBuilder,
          (
            TxnGroupMember,
            BaseReferences<
              _$FincyDatabase,
              $TxnGroupMembersTable,
              TxnGroupMember
            >,
          ),
          TxnGroupMember,
          PrefetchHooks Function()
        > {
  $$TxnGroupMembersTableTableManager(
    _$FincyDatabase db,
    $TxnGroupMembersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TxnGroupMembersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TxnGroupMembersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TxnGroupMembersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> groupId = const Value.absent(),
                Value<int> txnId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TxnGroupMembersCompanion(
                groupId: groupId,
                txnId: txnId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int groupId,
                required int txnId,
                Value<int> rowid = const Value.absent(),
              }) => TxnGroupMembersCompanion.insert(
                groupId: groupId,
                txnId: txnId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TxnGroupMembersTable, TxnGroupMember>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $TxnGroupMembersTable,
                    TxnGroupMember
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TxnGroupMembersTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $TxnGroupMembersTable,
      TxnGroupMember,
      $$TxnGroupMembersTableFilterComposer,
      $$TxnGroupMembersTableOrderingComposer,
      $$TxnGroupMembersTableAnnotationComposer,
      $$TxnGroupMembersTableCreateCompanionBuilder,
      $$TxnGroupMembersTableUpdateCompanionBuilder,
      (
        TxnGroupMember,
        BaseReferences<_$FincyDatabase, $TxnGroupMembersTable, TxnGroupMember>,
      ),
      TxnGroupMember,
      PrefetchHooks Function()
    >;
typedef $$CustomCategoriesTableCreateCompanionBuilder =
    CustomCategoriesCompanion Function({
      required String id,
      required String name,
      required String icon,
      required int colorIndex,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$CustomCategoriesTableUpdateCompanionBuilder =
    CustomCategoriesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> icon,
      Value<int> colorIndex,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$CustomCategoriesTableFilterComposer
    extends Composer<_$FincyDatabase, $CustomCategoriesTable> {
  $$CustomCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorIndex => $composableBuilder(
    column: $table.colorIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomCategoriesTableOrderingComposer
    extends Composer<_$FincyDatabase, $CustomCategoriesTable> {
  $$CustomCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorIndex => $composableBuilder(
    column: $table.colorIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomCategoriesTableAnnotationComposer
    extends Composer<_$FincyDatabase, $CustomCategoriesTable> {
  $$CustomCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get colorIndex => $composableBuilder(
    column: $table.colorIndex,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CustomCategoriesTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $CustomCategoriesTable,
          CustomCategoryRow,
          $$CustomCategoriesTableFilterComposer,
          $$CustomCategoriesTableOrderingComposer,
          $$CustomCategoriesTableAnnotationComposer,
          $$CustomCategoriesTableCreateCompanionBuilder,
          $$CustomCategoriesTableUpdateCompanionBuilder,
          (
            CustomCategoryRow,
            BaseReferences<
              _$FincyDatabase,
              $CustomCategoriesTable,
              CustomCategoryRow
            >,
          ),
          CustomCategoryRow,
          PrefetchHooks Function()
        > {
  $$CustomCategoriesTableTableManager(
    _$FincyDatabase db,
    $CustomCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<int> colorIndex = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomCategoriesCompanion(
                id: id,
                name: name,
                icon: icon,
                colorIndex: colorIndex,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String icon,
                required int colorIndex,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CustomCategoriesCompanion.insert(
                id: id,
                name: name,
                icon: icon,
                colorIndex: colorIndex,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomCategoriesTable, CustomCategoryRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $CustomCategoriesTable,
                    CustomCategoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $CustomCategoriesTable,
      CustomCategoryRow,
      $$CustomCategoriesTableFilterComposer,
      $$CustomCategoriesTableOrderingComposer,
      $$CustomCategoriesTableAnnotationComposer,
      $$CustomCategoriesTableCreateCompanionBuilder,
      $$CustomCategoriesTableUpdateCompanionBuilder,
      (
        CustomCategoryRow,
        BaseReferences<
          _$FincyDatabase,
          $CustomCategoriesTable,
          CustomCategoryRow
        >,
      ),
      CustomCategoryRow,
      PrefetchHooks Function()
    >;
typedef $$SeenEmailsTableCreateCompanionBuilder =
    SeenEmailsCompanion Function({
      required String messageId,
      required int bundleVersion,
      Value<int> rowid,
    });
typedef $$SeenEmailsTableUpdateCompanionBuilder =
    SeenEmailsCompanion Function({
      Value<String> messageId,
      Value<int> bundleVersion,
      Value<int> rowid,
    });

class $$SeenEmailsTableFilterComposer
    extends Composer<_$FincyDatabase, $SeenEmailsTable> {
  $$SeenEmailsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get messageId => $composableBuilder(
    column: $table.messageId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bundleVersion => $composableBuilder(
    column: $table.bundleVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SeenEmailsTableOrderingComposer
    extends Composer<_$FincyDatabase, $SeenEmailsTable> {
  $$SeenEmailsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get messageId => $composableBuilder(
    column: $table.messageId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bundleVersion => $composableBuilder(
    column: $table.bundleVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SeenEmailsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $SeenEmailsTable> {
  $$SeenEmailsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get messageId =>
      $composableBuilder(column: $table.messageId, builder: (column) => column);

  GeneratedColumn<int> get bundleVersion => $composableBuilder(
    column: $table.bundleVersion,
    builder: (column) => column,
  );
}

class $$SeenEmailsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $SeenEmailsTable,
          SeenEmailRow,
          $$SeenEmailsTableFilterComposer,
          $$SeenEmailsTableOrderingComposer,
          $$SeenEmailsTableAnnotationComposer,
          $$SeenEmailsTableCreateCompanionBuilder,
          $$SeenEmailsTableUpdateCompanionBuilder,
          (
            SeenEmailRow,
            BaseReferences<_$FincyDatabase, $SeenEmailsTable, SeenEmailRow>,
          ),
          SeenEmailRow,
          PrefetchHooks Function()
        > {
  $$SeenEmailsTableTableManager(_$FincyDatabase db, $SeenEmailsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeenEmailsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeenEmailsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeenEmailsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> messageId = const Value.absent(),
                Value<int> bundleVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeenEmailsCompanion(
                messageId: messageId,
                bundleVersion: bundleVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String messageId,
                required int bundleVersion,
                Value<int> rowid = const Value.absent(),
              }) => SeenEmailsCompanion.insert(
                messageId: messageId,
                bundleVersion: bundleVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SeenEmailsTable, SeenEmailRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $SeenEmailsTable,
                    SeenEmailRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeenEmailsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $SeenEmailsTable,
      SeenEmailRow,
      $$SeenEmailsTableFilterComposer,
      $$SeenEmailsTableOrderingComposer,
      $$SeenEmailsTableAnnotationComposer,
      $$SeenEmailsTableCreateCompanionBuilder,
      $$SeenEmailsTableUpdateCompanionBuilder,
      (
        SeenEmailRow,
        BaseReferences<_$FincyDatabase, $SeenEmailsTable, SeenEmailRow>,
      ),
      SeenEmailRow,
      PrefetchHooks Function()
    >;
typedef $$QuestionSnoozesTableCreateCompanionBuilder =
    QuestionSnoozesCompanion Function({
      required String key,
      required DateTime snoozedAt,
      Value<int> rowid,
    });
typedef $$QuestionSnoozesTableUpdateCompanionBuilder =
    QuestionSnoozesCompanion Function({
      Value<String> key,
      Value<DateTime> snoozedAt,
      Value<int> rowid,
    });

class $$QuestionSnoozesTableFilterComposer
    extends Composer<_$FincyDatabase, $QuestionSnoozesTable> {
  $$QuestionSnoozesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get snoozedAt => $composableBuilder(
    column: $table.snoozedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuestionSnoozesTableOrderingComposer
    extends Composer<_$FincyDatabase, $QuestionSnoozesTable> {
  $$QuestionSnoozesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get snoozedAt => $composableBuilder(
    column: $table.snoozedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuestionSnoozesTableAnnotationComposer
    extends Composer<_$FincyDatabase, $QuestionSnoozesTable> {
  $$QuestionSnoozesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<DateTime> get snoozedAt =>
      $composableBuilder(column: $table.snoozedAt, builder: (column) => column);
}

class $$QuestionSnoozesTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $QuestionSnoozesTable,
          QuestionSnoozeRow,
          $$QuestionSnoozesTableFilterComposer,
          $$QuestionSnoozesTableOrderingComposer,
          $$QuestionSnoozesTableAnnotationComposer,
          $$QuestionSnoozesTableCreateCompanionBuilder,
          $$QuestionSnoozesTableUpdateCompanionBuilder,
          (
            QuestionSnoozeRow,
            BaseReferences<
              _$FincyDatabase,
              $QuestionSnoozesTable,
              QuestionSnoozeRow
            >,
          ),
          QuestionSnoozeRow,
          PrefetchHooks Function()
        > {
  $$QuestionSnoozesTableTableManager(
    _$FincyDatabase db,
    $QuestionSnoozesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuestionSnoozesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuestionSnoozesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuestionSnoozesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<DateTime> snoozedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuestionSnoozesCompanion(
                key: key,
                snoozedAt: snoozedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required DateTime snoozedAt,
                Value<int> rowid = const Value.absent(),
              }) => QuestionSnoozesCompanion.insert(
                key: key,
                snoozedAt: snoozedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuestionSnoozesTable, QuestionSnoozeRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $QuestionSnoozesTable,
                    QuestionSnoozeRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuestionSnoozesTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $QuestionSnoozesTable,
      QuestionSnoozeRow,
      $$QuestionSnoozesTableFilterComposer,
      $$QuestionSnoozesTableOrderingComposer,
      $$QuestionSnoozesTableAnnotationComposer,
      $$QuestionSnoozesTableCreateCompanionBuilder,
      $$QuestionSnoozesTableUpdateCompanionBuilder,
      (
        QuestionSnoozeRow,
        BaseReferences<
          _$FincyDatabase,
          $QuestionSnoozesTable,
          QuestionSnoozeRow
        >,
      ),
      QuestionSnoozeRow,
      PrefetchHooks Function()
    >;
typedef $$PaymentPromptsTableCreateCompanionBuilder =
    PaymentPromptsCompanion Function({
      Value<int> txnId,
      Value<DateTime?> notifiedAt,
      Value<DateTime?> clearedAt,
      Value<DateTime?> handledAt,
      Value<String?> handledHow,
      Value<DateTime?> snoozedAt,
    });
typedef $$PaymentPromptsTableUpdateCompanionBuilder =
    PaymentPromptsCompanion Function({
      Value<int> txnId,
      Value<DateTime?> notifiedAt,
      Value<DateTime?> clearedAt,
      Value<DateTime?> handledAt,
      Value<String?> handledHow,
      Value<DateTime?> snoozedAt,
    });

class $$PaymentPromptsTableFilterComposer
    extends Composer<_$FincyDatabase, $PaymentPromptsTable> {
  $$PaymentPromptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get notifiedAt => $composableBuilder(
    column: $table.notifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get clearedAt => $composableBuilder(
    column: $table.clearedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get handledAt => $composableBuilder(
    column: $table.handledAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get handledHow => $composableBuilder(
    column: $table.handledHow,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get snoozedAt => $composableBuilder(
    column: $table.snoozedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PaymentPromptsTableOrderingComposer
    extends Composer<_$FincyDatabase, $PaymentPromptsTable> {
  $$PaymentPromptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get txnId => $composableBuilder(
    column: $table.txnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get notifiedAt => $composableBuilder(
    column: $table.notifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get clearedAt => $composableBuilder(
    column: $table.clearedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get handledAt => $composableBuilder(
    column: $table.handledAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get handledHow => $composableBuilder(
    column: $table.handledHow,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get snoozedAt => $composableBuilder(
    column: $table.snoozedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PaymentPromptsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $PaymentPromptsTable> {
  $$PaymentPromptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get txnId =>
      $composableBuilder(column: $table.txnId, builder: (column) => column);

  GeneratedColumn<DateTime> get notifiedAt => $composableBuilder(
    column: $table.notifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get clearedAt =>
      $composableBuilder(column: $table.clearedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get handledAt =>
      $composableBuilder(column: $table.handledAt, builder: (column) => column);

  GeneratedColumn<String> get handledHow => $composableBuilder(
    column: $table.handledHow,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get snoozedAt =>
      $composableBuilder(column: $table.snoozedAt, builder: (column) => column);
}

class $$PaymentPromptsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $PaymentPromptsTable,
          PaymentPromptRow,
          $$PaymentPromptsTableFilterComposer,
          $$PaymentPromptsTableOrderingComposer,
          $$PaymentPromptsTableAnnotationComposer,
          $$PaymentPromptsTableCreateCompanionBuilder,
          $$PaymentPromptsTableUpdateCompanionBuilder,
          (
            PaymentPromptRow,
            BaseReferences<
              _$FincyDatabase,
              $PaymentPromptsTable,
              PaymentPromptRow
            >,
          ),
          PaymentPromptRow,
          PrefetchHooks Function()
        > {
  $$PaymentPromptsTableTableManager(
    _$FincyDatabase db,
    $PaymentPromptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PaymentPromptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PaymentPromptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PaymentPromptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> txnId = const Value.absent(),
                Value<DateTime?> notifiedAt = const Value.absent(),
                Value<DateTime?> clearedAt = const Value.absent(),
                Value<DateTime?> handledAt = const Value.absent(),
                Value<String?> handledHow = const Value.absent(),
                Value<DateTime?> snoozedAt = const Value.absent(),
              }) => PaymentPromptsCompanion(
                txnId: txnId,
                notifiedAt: notifiedAt,
                clearedAt: clearedAt,
                handledAt: handledAt,
                handledHow: handledHow,
                snoozedAt: snoozedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> txnId = const Value.absent(),
                Value<DateTime?> notifiedAt = const Value.absent(),
                Value<DateTime?> clearedAt = const Value.absent(),
                Value<DateTime?> handledAt = const Value.absent(),
                Value<String?> handledHow = const Value.absent(),
                Value<DateTime?> snoozedAt = const Value.absent(),
              }) => PaymentPromptsCompanion.insert(
                txnId: txnId,
                notifiedAt: notifiedAt,
                clearedAt: clearedAt,
                handledAt: handledAt,
                handledHow: handledHow,
                snoozedAt: snoozedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PaymentPromptsTable, PaymentPromptRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $PaymentPromptsTable,
                    PaymentPromptRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PaymentPromptsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $PaymentPromptsTable,
      PaymentPromptRow,
      $$PaymentPromptsTableFilterComposer,
      $$PaymentPromptsTableOrderingComposer,
      $$PaymentPromptsTableAnnotationComposer,
      $$PaymentPromptsTableCreateCompanionBuilder,
      $$PaymentPromptsTableUpdateCompanionBuilder,
      (
        PaymentPromptRow,
        BaseReferences<_$FincyDatabase, $PaymentPromptsTable, PaymentPromptRow>,
      ),
      PaymentPromptRow,
      PrefetchHooks Function()
    >;
typedef $$BalanceGapDismissalsTableCreateCompanionBuilder =
    BalanceGapDismissalsCompanion Function({
      required String bank,
      required String accountLast4,
      required int fromEventId,
      required int toEventId,
      Value<int> rowid,
    });
typedef $$BalanceGapDismissalsTableUpdateCompanionBuilder =
    BalanceGapDismissalsCompanion Function({
      Value<String> bank,
      Value<String> accountLast4,
      Value<int> fromEventId,
      Value<int> toEventId,
      Value<int> rowid,
    });

class $$BalanceGapDismissalsTableFilterComposer
    extends Composer<_$FincyDatabase, $BalanceGapDismissalsTable> {
  $$BalanceGapDismissalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bank => $composableBuilder(
    column: $table.bank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromEventId => $composableBuilder(
    column: $table.fromEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toEventId => $composableBuilder(
    column: $table.toEventId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BalanceGapDismissalsTableOrderingComposer
    extends Composer<_$FincyDatabase, $BalanceGapDismissalsTable> {
  $$BalanceGapDismissalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bank => $composableBuilder(
    column: $table.bank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromEventId => $composableBuilder(
    column: $table.fromEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toEventId => $composableBuilder(
    column: $table.toEventId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BalanceGapDismissalsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $BalanceGapDismissalsTable> {
  $$BalanceGapDismissalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bank =>
      $composableBuilder(column: $table.bank, builder: (column) => column);

  GeneratedColumn<String> get accountLast4 => $composableBuilder(
    column: $table.accountLast4,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fromEventId => $composableBuilder(
    column: $table.fromEventId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get toEventId =>
      $composableBuilder(column: $table.toEventId, builder: (column) => column);
}

class $$BalanceGapDismissalsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $BalanceGapDismissalsTable,
          BalanceGapDismissalRow,
          $$BalanceGapDismissalsTableFilterComposer,
          $$BalanceGapDismissalsTableOrderingComposer,
          $$BalanceGapDismissalsTableAnnotationComposer,
          $$BalanceGapDismissalsTableCreateCompanionBuilder,
          $$BalanceGapDismissalsTableUpdateCompanionBuilder,
          (
            BalanceGapDismissalRow,
            BaseReferences<
              _$FincyDatabase,
              $BalanceGapDismissalsTable,
              BalanceGapDismissalRow
            >,
          ),
          BalanceGapDismissalRow,
          PrefetchHooks Function()
        > {
  $$BalanceGapDismissalsTableTableManager(
    _$FincyDatabase db,
    $BalanceGapDismissalsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BalanceGapDismissalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BalanceGapDismissalsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$BalanceGapDismissalsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> bank = const Value.absent(),
                Value<String> accountLast4 = const Value.absent(),
                Value<int> fromEventId = const Value.absent(),
                Value<int> toEventId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BalanceGapDismissalsCompanion(
                bank: bank,
                accountLast4: accountLast4,
                fromEventId: fromEventId,
                toEventId: toEventId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bank,
                required String accountLast4,
                required int fromEventId,
                required int toEventId,
                Value<int> rowid = const Value.absent(),
              }) => BalanceGapDismissalsCompanion.insert(
                bank: bank,
                accountLast4: accountLast4,
                fromEventId: fromEventId,
                toEventId: toEventId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $BalanceGapDismissalsTable,
                    BalanceGapDismissalRow
                  >(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $BalanceGapDismissalsTable,
                    BalanceGapDismissalRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BalanceGapDismissalsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $BalanceGapDismissalsTable,
      BalanceGapDismissalRow,
      $$BalanceGapDismissalsTableFilterComposer,
      $$BalanceGapDismissalsTableOrderingComposer,
      $$BalanceGapDismissalsTableAnnotationComposer,
      $$BalanceGapDismissalsTableCreateCompanionBuilder,
      $$BalanceGapDismissalsTableUpdateCompanionBuilder,
      (
        BalanceGapDismissalRow,
        BaseReferences<
          _$FincyDatabase,
          $BalanceGapDismissalsTable,
          BalanceGapDismissalRow
        >,
      ),
      BalanceGapDismissalRow,
      PrefetchHooks Function()
    >;
typedef $$CustomSubcategoriesTableCreateCompanionBuilder =
    CustomSubcategoriesCompanion Function({
      required String id,
      required String category,
      required String name,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$CustomSubcategoriesTableUpdateCompanionBuilder =
    CustomSubcategoriesCompanion Function({
      Value<String> id,
      Value<String> category,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$CustomSubcategoriesTableFilterComposer
    extends Composer<_$FincyDatabase, $CustomSubcategoriesTable> {
  $$CustomSubcategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomSubcategoriesTableOrderingComposer
    extends Composer<_$FincyDatabase, $CustomSubcategoriesTable> {
  $$CustomSubcategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomSubcategoriesTableAnnotationComposer
    extends Composer<_$FincyDatabase, $CustomSubcategoriesTable> {
  $$CustomSubcategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CustomSubcategoriesTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $CustomSubcategoriesTable,
          CustomSubcategoryRow,
          $$CustomSubcategoriesTableFilterComposer,
          $$CustomSubcategoriesTableOrderingComposer,
          $$CustomSubcategoriesTableAnnotationComposer,
          $$CustomSubcategoriesTableCreateCompanionBuilder,
          $$CustomSubcategoriesTableUpdateCompanionBuilder,
          (
            CustomSubcategoryRow,
            BaseReferences<
              _$FincyDatabase,
              $CustomSubcategoriesTable,
              CustomSubcategoryRow
            >,
          ),
          CustomSubcategoryRow,
          PrefetchHooks Function()
        > {
  $$CustomSubcategoriesTableTableManager(
    _$FincyDatabase db,
    $CustomSubcategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomSubcategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomSubcategoriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CustomSubcategoriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomSubcategoriesCompanion(
                id: id,
                category: category,
                name: name,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String category,
                required String name,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CustomSubcategoriesCompanion.insert(
                id: id,
                category: category,
                name: name,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomSubcategoriesTable, CustomSubcategoryRow>(
                    table,
                  ),
                  BaseReferences<
                    _$FincyDatabase,
                    $CustomSubcategoriesTable,
                    CustomSubcategoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomSubcategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $CustomSubcategoriesTable,
      CustomSubcategoryRow,
      $$CustomSubcategoriesTableFilterComposer,
      $$CustomSubcategoriesTableOrderingComposer,
      $$CustomSubcategoriesTableAnnotationComposer,
      $$CustomSubcategoriesTableCreateCompanionBuilder,
      $$CustomSubcategoriesTableUpdateCompanionBuilder,
      (
        CustomSubcategoryRow,
        BaseReferences<
          _$FincyDatabase,
          $CustomSubcategoriesTable,
          CustomSubcategoryRow
        >,
      ),
      CustomSubcategoryRow,
      PrefetchHooks Function()
    >;
typedef $$CustomBudgetsTableCreateCompanionBuilder =
    CustomBudgetsCompanion Function({
      Value<int> id,
      required String name,
      required int amountPaise,
      required String period,
      Value<String?> firstDay,
      Value<String?> lastDay,
      required String categories,
      required String payees,
      required DateTime createdAt,
    });
typedef $$CustomBudgetsTableUpdateCompanionBuilder =
    CustomBudgetsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> amountPaise,
      Value<String> period,
      Value<String?> firstDay,
      Value<String?> lastDay,
      Value<String> categories,
      Value<String> payees,
      Value<DateTime> createdAt,
    });

class $$CustomBudgetsTableFilterComposer
    extends Composer<_$FincyDatabase, $CustomBudgetsTable> {
  $$CustomBudgetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get period => $composableBuilder(
    column: $table.period,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get firstDay => $composableBuilder(
    column: $table.firstDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDay => $composableBuilder(
    column: $table.lastDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payees => $composableBuilder(
    column: $table.payees,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomBudgetsTableOrderingComposer
    extends Composer<_$FincyDatabase, $CustomBudgetsTable> {
  $$CustomBudgetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get period => $composableBuilder(
    column: $table.period,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get firstDay => $composableBuilder(
    column: $table.firstDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDay => $composableBuilder(
    column: $table.lastDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payees => $composableBuilder(
    column: $table.payees,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomBudgetsTableAnnotationComposer
    extends Composer<_$FincyDatabase, $CustomBudgetsTable> {
  $$CustomBudgetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get amountPaise => $composableBuilder(
    column: $table.amountPaise,
    builder: (column) => column,
  );

  GeneratedColumn<String> get period =>
      $composableBuilder(column: $table.period, builder: (column) => column);

  GeneratedColumn<String> get firstDay =>
      $composableBuilder(column: $table.firstDay, builder: (column) => column);

  GeneratedColumn<String> get lastDay =>
      $composableBuilder(column: $table.lastDay, builder: (column) => column);

  GeneratedColumn<String> get categories => $composableBuilder(
    column: $table.categories,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payees =>
      $composableBuilder(column: $table.payees, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CustomBudgetsTableTableManager
    extends
        RootTableManager<
          _$FincyDatabase,
          $CustomBudgetsTable,
          CustomBudgetRow,
          $$CustomBudgetsTableFilterComposer,
          $$CustomBudgetsTableOrderingComposer,
          $$CustomBudgetsTableAnnotationComposer,
          $$CustomBudgetsTableCreateCompanionBuilder,
          $$CustomBudgetsTableUpdateCompanionBuilder,
          (
            CustomBudgetRow,
            BaseReferences<
              _$FincyDatabase,
              $CustomBudgetsTable,
              CustomBudgetRow
            >,
          ),
          CustomBudgetRow,
          PrefetchHooks Function()
        > {
  $$CustomBudgetsTableTableManager(
    _$FincyDatabase db,
    $CustomBudgetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomBudgetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomBudgetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomBudgetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> amountPaise = const Value.absent(),
                Value<String> period = const Value.absent(),
                Value<String?> firstDay = const Value.absent(),
                Value<String?> lastDay = const Value.absent(),
                Value<String> categories = const Value.absent(),
                Value<String> payees = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => CustomBudgetsCompanion(
                id: id,
                name: name,
                amountPaise: amountPaise,
                period: period,
                firstDay: firstDay,
                lastDay: lastDay,
                categories: categories,
                payees: payees,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required int amountPaise,
                required String period,
                Value<String?> firstDay = const Value.absent(),
                Value<String?> lastDay = const Value.absent(),
                required String categories,
                required String payees,
                required DateTime createdAt,
              }) => CustomBudgetsCompanion.insert(
                id: id,
                name: name,
                amountPaise: amountPaise,
                period: period,
                firstDay: firstDay,
                lastDay: lastDay,
                categories: categories,
                payees: payees,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomBudgetsTable, CustomBudgetRow>(table),
                  BaseReferences<
                    _$FincyDatabase,
                    $CustomBudgetsTable,
                    CustomBudgetRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomBudgetsTableProcessedTableManager =
    ProcessedTableManager<
      _$FincyDatabase,
      $CustomBudgetsTable,
      CustomBudgetRow,
      $$CustomBudgetsTableFilterComposer,
      $$CustomBudgetsTableOrderingComposer,
      $$CustomBudgetsTableAnnotationComposer,
      $$CustomBudgetsTableCreateCompanionBuilder,
      $$CustomBudgetsTableUpdateCompanionBuilder,
      (
        CustomBudgetRow,
        BaseReferences<_$FincyDatabase, $CustomBudgetsTable, CustomBudgetRow>,
      ),
      CustomBudgetRow,
      PrefetchHooks Function()
    >;

class $FincyDatabaseManager {
  final _$FincyDatabase _db;
  $FincyDatabaseManager(this._db);
  $$SourceEventsTableTableManager get sourceEvents =>
      $$SourceEventsTableTableManager(_db, _db.sourceEvents);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$TxnEventsTableTableManager get txnEvents =>
      $$TxnEventsTableTableManager(_db, _db.txnEvents);
  $$IngestStatsTableTableManager get ingestStats =>
      $$IngestStatsTableTableManager(_db, _db.ingestStats);
  $$CursorsTableTableManager get cursors =>
      $$CursorsTableTableManager(_db, _db.cursors);
  $$BudgetsTableTableManager get budgets =>
      $$BudgetsTableTableManager(_db, _db.budgets);
  $$CategoryRulesTableTableManager get categoryRules =>
      $$CategoryRulesTableTableManager(_db, _db.categoryRules);
  $$TxnClassificationTableTableManager get txnClassification =>
      $$TxnClassificationTableTableManager(_db, _db.txnClassification);
  $$UserDecisionsTableTableManager get userDecisions =>
      $$UserDecisionsTableTableManager(_db, _db.userDecisions);
  $$PatternCandidatesTableTableManager get patternCandidates =>
      $$PatternCandidatesTableTableManager(_db, _db.patternCandidates);
  $$ScanIntentsTableTableManager get scanIntents =>
      $$ScanIntentsTableTableManager(_db, _db.scanIntents);
  $$TipDismissalsTableTableManager get tipDismissals =>
      $$TipDismissalsTableTableManager(_db, _db.tipDismissals);
  $$EmailSendersTableTableManager get emailSenders =>
      $$EmailSendersTableTableManager(_db, _db.emailSenders);
  $$TxnGroupsTableTableManager get txnGroups =>
      $$TxnGroupsTableTableManager(_db, _db.txnGroups);
  $$TxnGroupMembersTableTableManager get txnGroupMembers =>
      $$TxnGroupMembersTableTableManager(_db, _db.txnGroupMembers);
  $$CustomCategoriesTableTableManager get customCategories =>
      $$CustomCategoriesTableTableManager(_db, _db.customCategories);
  $$SeenEmailsTableTableManager get seenEmails =>
      $$SeenEmailsTableTableManager(_db, _db.seenEmails);
  $$QuestionSnoozesTableTableManager get questionSnoozes =>
      $$QuestionSnoozesTableTableManager(_db, _db.questionSnoozes);
  $$PaymentPromptsTableTableManager get paymentPrompts =>
      $$PaymentPromptsTableTableManager(_db, _db.paymentPrompts);
  $$BalanceGapDismissalsTableTableManager get balanceGapDismissals =>
      $$BalanceGapDismissalsTableTableManager(_db, _db.balanceGapDismissals);
  $$CustomSubcategoriesTableTableManager get customSubcategories =>
      $$CustomSubcategoriesTableTableManager(_db, _db.customSubcategories);
  $$CustomBudgetsTableTableManager get customBudgets =>
      $$CustomBudgetsTableTableManager(_db, _db.customBudgets);
}
