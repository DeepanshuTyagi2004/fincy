/// Where a message came from. A payment seen on more than one channel is one
/// transaction. `statement` is a row a bank statement added; it stays on the
/// phone.
enum Channel { sms, email, notification, statement }
