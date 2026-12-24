// Dialogs, banners, short notes and error pages. Each family shares four designs from templates.js.
const D = 'Dialogs', B = 'Banners', N = 'Short notes', S = 'Empty, loading and errors';
[
  ['dlg-sign-out', { title: 'Sign out?', over: 'settings', body: 'Your payments stay on this phone. Splits stop updating until you sign in again.', yes: 'Sign out', no: 'Stay signed in', yesTo: 'signin' }],
  ['dlg-sign-out-all', { title: 'Sign out everywhere?', over: 'settings', body: 'Every phone using your account is signed out, this one too.', yes: 'Sign out everywhere', no: 'Cancel', yesTo: 'signin' }],
  ['dlg-delete-account', { title: 'Delete your account?', over: 'set-delete', danger: 1, body: 'Your account, your splits and your backup are deleted for good. Friends keep their own copy of shared splits.', yes: 'Delete account', no: 'Keep it', yesTo: 'account-deleted' }],
  ['dlg-unlink-gmail', { title: 'Unlink Gmail?', over: 'set-email', body: 'Fincy stops reading bank emails. Payments it already found stay.', yes: 'Unlink', no: 'Keep linked', said: 'Gmail unlinked' }],
  ['dlg-delete-entry', { title: 'Delete this payment?', over: 'txn', danger: 1, body: () => `${money(87600)} leaves your totals. The bank message stays in your inbox.`, yes: 'Delete', no: 'Keep', said: 'Payment deleted' }],
  ['dlg-open-linked', { title: 'Open the linked payment?', over: 'linked-group', body: 'This payment is counted together with another one.', yes: 'Open', no: 'Stay here', yesTo: 'txn' }],
  ['dlg-remove-budget', { title: 'Remove the Food budget?', over: 'budget-edit', danger: 1, body: 'Your payments stay. Only the limit goes.', yes: 'Remove', no: 'Keep', yesTo: 'budgets', dye: 'Food' }],
  ['dlg-delete-category', { title: 'Delete this category?', over: 'category-manage', danger: 1, body: 'Its payments go back to not sorted.', yes: 'Delete', no: 'Keep', said: 'Category deleted' }],
  ['dlg-remove-person', { title: 'Remove Dev from Goa trip?', over: 'group-settings', danger: 1, body: 'Old splits keep Dev in them. New ones will not.', yes: 'Remove', no: 'Cancel', said: 'Dev removed' }],
  ['dlg-leave-group', { title: 'Leave Goa trip?', over: 'group-settings', body: () => `You are still owed ${money(62000)} here. Settle first if you can.`, yes: 'Leave', no: 'Stay', yesTo: 'splits' }],
  ['dlg-delete-group', { title: 'Delete Goa trip?', over: 'group-settings', danger: 1, body: 'Its splits are deleted for everyone in the group.', yes: 'Delete group', no: 'Keep', yesTo: 'splits' }],
  ['dlg-delete-split', { title: 'Delete this split?', over: 'split-detail', danger: 1, body: 'Nobody owes anything for it any more. Your own payment stays.', yes: 'Delete split', no: 'Keep', yesTo: 'splits' }],
  ['dlg-delete-settlement', { title: 'Delete this settlement?', over: 'settlement', danger: 1, body: 'The amount becomes owed again.', yes: 'Delete', no: 'Keep', yesTo: 'person' }],
  ['dlg-statement-password', { title: 'This statement has a password', over: 'statement-import', body: 'Banks often use your birth date or customer number. It is used once and not kept.', yes: 'Open statement', no: 'Cancel', yesTo: 'statement-preview', extra: () => ui.field('Password', { type: 'password' }) }],
  ['dlg-alerts-sms', { title: 'Read new bank messages?', over: 'set-alerts', body: 'Fincy reads bank messages as they arrive, so a payment shows up in seconds. The message text never leaves this phone.', yes: 'Allow', no: 'Not now', said: 'Payment alerts are on' }],
  ['dlg-alerts-access', { title: 'Read payment app notifications?', over: 'set-alerts', body: 'Some banks only notify and never send a message. Fincy reads those and ignores the rest.', yes: 'Open phone settings', no: 'Not now', said: 'Opens phone settings' }],
  ['dlg-start-fresh', { title: 'Start fresh?', over: 'st-key-error', danger: 1, body: 'What is stored on this phone is erased. Fincy then reads your messages again.', yes: 'Erase and start', no: 'Cancel', yesTo: 'welcome' }],
  ['dlg-forget-rule', { title: 'Forget this rule?', over: 'rules', body: 'Payments to Ramesh Kumar will ask again. Sorted ones stay sorted.', yes: 'Forget', no: 'Keep', said: 'Rule forgotten' }],
  ['dlg-clear-inbox', { title: 'Clear your inbox?', over: 'inbox', body: 'Everything here is marked as seen.', yes: 'Clear', no: 'Cancel', yesTo: 'inbox-empty' }],
  ['dlg-unlink-group', { title: 'Count these separately?', over: 'linked-group', body: 'Both payments go back into your totals.', yes: 'Separate', no: 'Keep as one', said: 'Counted separately' }],
  ['dlg-contacts', { title: 'Pick from your contacts?', over: 'add-person', body: 'Fincy shows them here and keeps only the person you pick.', yes: 'Allow', no: 'Type a number', yesTo: 'contact-pick' }],
  ['dlg-push', { title: 'Hear about splits?', over: 'splits', body: 'A short note when someone splits with you or settles up.', yes: 'Turn on', no: 'Not now', said: 'Split updates are on', dye: '~Transport' }],
].forEach(([id, o]) => dialog(id, { group: D, ...o }));

[
  ['ban-sms', { name: 'Message access is off', text: 'Fincy cannot read bank messages', detail: 'New payments will not show up.', act: 'Turn on', actTo: { go: 'sms-access' }, icon: 'message', dye: '~Food' }],
  ['ban-catchup', { name: 'Catch-up failed', text: 'Some messages were not read', detail: 'Totals may be missing recent payments.', act: 'Try again', actTo: { say: 'Reading again' }, icon: 'refresh', dye: '~Bills' }],
  ['ban-notif', { name: 'Notification nudge', text: 'Sort a payment right as it happens', detail: 'One question, straight after you pay.', act: 'Turn on', actTo: { go: 'notif-permission' }, no: 'Not now', icon: 'bell', dye: '~Personal' }],
  ['ban-gap', { name: 'Balance gap', text: () => `${money(48000)} came in without a message`, detail: 'slice account, 20 to 21 Dec.', act: 'Check it', actTo: { go: 'balance-checks' }, no: 'Not now', icon: 'wallet', dye: '~Shopping' }],
  ['ban-invites', { name: 'Split invites', text: '2 friends added you to a split', act: 'See invites', actTo: { go: 'invites' }, no: 'Later', icon: 'users', dye: '~Transport' }],
  ['ban-owed', { name: 'You owe someone', text: () => `You owe Dev ${money(48000)}`, detail: 'From Goa trip.', act: 'Settle', actTo: { go: 'settle' }, no: 'Later', icon: 'swap', dye: '~Rent' }],
  ['ban-unsorted', { name: 'Not sorted this month', text: () => `${money(spentOn(undefined) || spentOn(null) || 165000)} is not sorted yet`, act: 'Sort now', actTo: { go: 'just-paid' }, icon: 'tag', dye: '~Groceries' }],
  ['ban-offline', { name: 'Offline', over: 'splits', text: 'You are offline', detail: 'Splits show what was here last.', act: 'Try again', actTo: { say: 'Still offline' }, icon: 'offline', dye: '~Personal' }],
  ['ban-reverify', { name: 'Verify your number', over: 'splits', text: 'Verify your number to keep splitting', act: 'Verify', actTo: { go: 'reverify' }, icon: 'phone', dye: '~Health' }],
  ['ban-email', { name: 'Gmail needs a new link', over: 'settings', text: 'Gmail stopped sharing bank emails', act: 'Link again', actTo: { go: 'set-email' }, icon: 'mail', dye: '~Entertainment' }],
  ['ban-budget', { name: 'Budget nearly used', over: 'budgets', text: 'Shopping is close to its limit', detail: '8 days left in December.', act: 'See it', actTo: { go: 'budget-detail' }, no: 'Fine', icon: 'target', dye: 'Shopping' }],
  ['ban-cleared', { name: 'Data was cleared', text: 'This phone started over', detail: 'Its storage was cleared, so Fincy is reading your messages again.', act: 'Got it', icon: 'info', dye: '~Subscriptions' }],
].forEach(([id, o]) => banner(id, { group: B, ...o }));

[
  ['note-sorted', { text: 'Sorted as groceries', act: 'Undo' }], ['note-deleted', { text: 'Payment deleted', act: 'Undo', over: 'transactions' }],
  ['note-split', { text: 'Split sent to 2 people', act: 'View', over: 'splits' }], ['note-copied', { text: 'UPI ID copied', over: 'upi-ids' }],
  ['note-failed', { text: 'Could not save. Try again.', act: 'Retry', over: 'txn' }], ['note-export', { text: 'Export saved to Downloads', over: 'set-export' }],
  ['note-updated', { text: '3 new payments found' }], ['note-settled', { text: 'Settled with Dev', act: 'Undo', over: 'person' }],
].forEach(([id, o]) => snack(id, { group: N, ...o }));

[
  ['st-empty-home', { name: 'Home, no payments yet', title: 'Nothing spent yet', body: 'Your next payment shows up here by itself. You can also add one.', act: 'Add a payment', actTo: { go: 'add' }, no: 'Import a statement', noTo: { go: 'statement-import' }, tab: 'Home', head: 'December', icon: 'wallet' }],
  ['st-no-sms', { name: 'Home, no message access', title: 'Let Fincy read bank messages', body: 'They stay on this phone. Without them you add payments by hand.', act: 'Turn on', actTo: { go: 'sms-access' }, no: 'Add by hand', noTo: { go: 'add' }, tab: 'Home', head: 'December', icon: 'message', dye: '~Transport' }],
  ['st-startup-error', { name: 'Could not start', title: 'Fincy could not open', body: 'Your data is safe. Close the app and open it again.', act: 'Try again', icon: 'warn', dye: '~Food' }],
  ['st-key-error', { name: 'Data cannot be unlocked', title: 'This phone cannot unlock your data', body: 'Its key is missing, often after a phone restore. Starting fresh reads your messages again.', act: 'Start fresh', actTo: { open: 'dlg-start-fresh' }, no: 'Get help', noTo: { go: 'help' }, icon: 'key', dye: '~Rent' }],
  ['st-offline', { name: 'Offline', title: 'You are offline', body: 'Your own payments still work. Splits come back with the internet.', act: 'Try again', actTo: { say: 'Still offline' }, no: 'Go to Home', noTo: { go: 'home' }, icon: 'offline' }],
  ['st-unreachable', { name: 'Server not answering', title: 'Splits are not loading', body: 'Fincy is not answering right now. Nothing is lost.', act: 'Try again', actTo: { go: 'splits' }, icon: 'refresh', dye: '~Bills', tab: 'Splits', head: 'Splits' }],
  ['st-not-found', { name: 'Not found', title: 'That page is gone', body: 'It was moved or deleted.', act: 'Go to Home', icon: 'search', dye: '~Entertainment', head: '' }],
  ['st-loading', { name: 'Loading', title: 'One moment', body: 'Adding up your payments.', wait: 1, icon: 'clock', dye: '~Subscriptions' }],
  ['st-insights-error', { name: 'Insights failed', title: 'Insights did not load', body: 'Your payments are fine. This page is not.', act: 'Try again', actTo: { go: 'insights' }, tab: 'Insights', head: 'Insights', icon: 'chart', dye: '~Health' }],
  ['st-budgets-error', { name: 'Budgets failed', title: 'Budgets did not load', body: 'Your limits are safe.', act: 'Try again', actTo: { go: 'budgets' }, tab: 'Budgets', head: 'Budgets', icon: 'target', dye: '~Shopping' }],
  ['st-splits-error', { name: 'Splits failed', title: 'Splits did not load', body: 'What people owe you has not changed.', act: 'Try again', actTo: { go: 'splits' }, tab: 'Splits', head: 'Splits', icon: 'users', dye: '~Transport' }],
  ['st-patterns-error', { name: 'Patterns failed', title: 'Patterns did not load', body: 'Try again in a moment.', act: 'Try again', actTo: { go: 'patterns' }, head: 'Patterns', icon: 'repeat', dye: '~Subscriptions' }],
  ['st-statement-scan', { name: 'Statement is a photo', title: 'This statement is a picture', body: 'Fincy needs one with real text. Download the PDF from your bank instead.', act: 'Pick another', actTo: { go: 'statement-import' }, head: 'Statement', icon: 'image', dye: '~Bills' }],
  ['st-statement-unreadable', { name: 'Statement not understood', title: 'Fincy cannot read this one', body: 'It may be from a bank Fincy does not know yet.', act: 'Pick another', actTo: { go: 'statement-import' }, no: 'Ask for this bank', noTo: { go: 'bank-request' }, head: 'Statement', icon: 'file', dye: '~Food' }],
  ['st-statement-nothing', { name: 'Statement has nothing new', title: 'You already have all of it', body: 'Every payment in this statement was already here.', act: 'See payments', actTo: { go: 'transactions' }, head: 'Statement', icon: 'check', dye: '~Groceries' }],
].forEach(([id, o]) => state(id, { group: S, ...o }));
