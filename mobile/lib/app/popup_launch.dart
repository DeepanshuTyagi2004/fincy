import '../features/alerts/payment_popup.dart';

/// A payment popup a notification button asked for, as the iOS launch route
/// carries it: `fincy://popup/split/<id>` or `fincy://popup/change/<id>`.
///
/// Android also hands over the payment's [paise] and [payee] (the notification's
/// own text), so the popup draws its header before the ledger opens; both are
/// null for an older intent and for iOS.
class PopupLaunch {
  const PopupLaunch(this.txnId, this.action, {this.paise, this.payee});

  final int txnId;
  final PopupAction action;
  final int? paise;
  final String? payee;
}

final _popupRoute = RegExp(r'^fincy://popup/(split|change)/(\d{1,18})$');

/// The popup [route] asks for; null for any other route, or none. The route
/// comes from storage the app wrote itself, but it is parsed strictly anyway.
PopupLaunch? parsePopupRoute(String? route) {
  final m = route == null ? null : _popupRoute.firstMatch(route);
  if (m == null) return null;
  return PopupLaunch(
    int.parse(m[2]!),
    m[1] == 'split' ? PopupAction.split : PopupAction.change,
  );
}
