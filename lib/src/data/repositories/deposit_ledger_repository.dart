import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

enum DepositAction {
  proposeHold('propose_hold'),
  confirmHold('confirm_hold'),
  disputeHold('dispute_hold'),
  proposeSettlement('propose_settlement'),
  confirmSettlement('confirm_settlement'),
  disputeSettlement('dispute_settlement');

  const DepositAction(this.apiValue);
  final String apiValue;

  static DepositAction fromApi(String value) =>
      values.firstWhere((action) => action.apiValue == value);

  bool get takesAmount => this == proposeHold || this == proposeSettlement;
  bool get isDispute => this == disputeHold || this == disputeSettlement;
}

class DepositEvent {
  DepositEvent.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String?,
      action = DepositAction.fromApi(json['action'] as String),
      actor = json['actor'] as String,
      amount = json['amountJod'] as String,
      returned = json['returnJod'] as String?,
      note = json['note'] as String?,
      time = DateTime.parse(json['createdAt'] as String);

  final DepositAction action;
  final String? id;
  final String actor;
  final String amount;
  final String? returned;
  final String? note;
  final DateTime time;
}

class DepositLedger {
  DepositLedger.fromJson(String contractId, Map<String, dynamic> json)
    : state = json['state'] as String,
      latestEventId = json['latestEventId'] as String?,
      amount = json['amountJod'] as String?,
      returned = json['returnJod'] as String?,
      actions = (json['actions'] as List<dynamic>)
          .map((value) => DepositAction.fromApi(value as String))
          .toList(growable: false),
      events = (json['events'] as List<dynamic>)
          .map((value) => DepositEvent.fromJson(value as Map<String, dynamic>))
          .toList(growable: false),
      nextBefore = json['nextBefore'] as int? {
    if (json['contractId'] != contractId ||
        json['mode'] != 'simulated' ||
        json['currency'] != 'JOD') {
      throw const FormatException('Unexpected simulated deposit response');
    }
  }

  final String state;
  final String? latestEventId;
  final String? amount;
  final String? returned;
  final List<DepositAction> actions;
  final List<DepositEvent> events;
  final int? nextBefore;
}

class DepositCommand {
  DepositCommand(this.action, this.expectedEventId, this.amount, this.note)
    : key = newConnectedCommandKey();

  final DepositAction action;
  final String? expectedEventId;
  final String? amount;
  final String? note;
  final String key;

  Map<String, Object?> toJson() => {
    'action': action.apiValue,
    'expectedEventId': expectedEventId,
    if (amount != null) 'amountJod': amount,
    if (note != null) 'note': note,
  };
}

class DepositLedgerRepository {
  const DepositLedgerRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<DepositLedger> read(String contractId, {int? before}) async =>
      DepositLedger.fromJson(
        contractId,
        readApiObject(
          await _account.sendAuthenticated('GET', [
            'deposit-ledger',
            contractId,
          ], query: before == null ? null : {'before': before.toString()}),
        ),
      );

  Future<DepositLedger> record(
    String contractId,
    DepositCommand command,
  ) async => DepositLedger.fromJson(
    contractId,
    readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['deposit-ledger', contractId, 'events'],
        commandKey: command.key,
        body: command.toJson(),
      ),
    ),
  );
}

final depositLedgerRepositoryProvider = Provider<DepositLedgerRepository>(
  (ref) =>
      DepositLedgerRepository(ref.watch(connectedAccountRepositoryProvider)),
);
