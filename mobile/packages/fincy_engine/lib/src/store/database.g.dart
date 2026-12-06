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
          ..write('method: $method')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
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
  );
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
          other.method == this.method);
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
          ..write('method: $method')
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
          ..write('method: $method')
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
          other.method == this.method);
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
          ..write('method: $method')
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
  @override
  List<GeneratedColumn> get $columns => [pattern, category, source];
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
  const RuleRow({
    required this.pattern,
    required this.category,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pattern'] = Variable<String>(pattern);
    map['category'] = Variable<String>(category);
    map['source'] = Variable<String>(source);
    return map;
  }

  CategoryRulesCompanion toCompanion(bool nullToAbsent) {
    return CategoryRulesCompanion(
      pattern: Value(pattern),
      category: Value(category),
      source: Value(source),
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
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pattern': serializer.toJson<String>(pattern),
      'category': serializer.toJson<String>(category),
      'source': serializer.toJson<String>(source),
    };
  }

  RuleRow copyWith({String? pattern, String? category, String? source}) =>
      RuleRow(
        pattern: pattern ?? this.pattern,
        category: category ?? this.category,
        source: source ?? this.source,
      );
  RuleRow copyWithCompanion(CategoryRulesCompanion data) {
    return RuleRow(
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      category: data.category.present ? data.category.value : this.category,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RuleRow(')
          ..write('pattern: $pattern, ')
          ..write('category: $category, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(pattern, category, source);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RuleRow &&
          other.pattern == this.pattern &&
          other.category == this.category &&
          other.source == this.source);
}

class CategoryRulesCompanion extends UpdateCompanion<RuleRow> {
  final Value<String> pattern;
  final Value<String> category;
  final Value<String> source;
  final Value<int> rowid;
  const CategoryRulesCompanion({
    this.pattern = const Value.absent(),
    this.category = const Value.absent(),
    this.source = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryRulesCompanion.insert({
    required String pattern,
    required String category,
    required String source,
    this.rowid = const Value.absent(),
  }) : pattern = Value(pattern),
       category = Value(category),
       source = Value(source);
  static Insertable<RuleRow> custom({
    Expression<String>? pattern,
    Expression<String>? category,
    Expression<String>? source,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pattern != null) 'pattern': pattern,
      if (category != null) 'category': category,
      if (source != null) 'source': source,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryRulesCompanion copyWith({
    Value<String>? pattern,
    Value<String>? category,
    Value<String>? source,
    Value<int>? rowid,
  }) {
    return CategoryRulesCompanion(
      pattern: pattern ?? this.pattern,
      category: category ?? this.category,
      source: source ?? this.source,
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
          ..write('rowid: $rowid')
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
  late final Index transactionsOccurredAt = Index(
    'transactions_occurred_at',
    'CREATE INDEX transactions_occurred_at ON transactions (occurred_at)',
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
    sourceEventsInboxId,
    sourceEventsFingerprint,
    sourceEventsReference,
    transactionsOccurredAt,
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
      Value<int> rowid,
    });
typedef $$CategoryRulesTableUpdateCompanionBuilder =
    CategoryRulesCompanion Function({
      Value<String> pattern,
      Value<String> category,
      Value<String> source,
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
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion(
                pattern: pattern,
                category: category,
                source: source,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pattern,
                required String category,
                required String source,
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion.insert(
                pattern: pattern,
                category: category,
                source: source,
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
}
