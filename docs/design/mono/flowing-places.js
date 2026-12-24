// Every card, dialog, banner, panel and message in the app, in its own words. Names and amounts are samples.
const ask = (where, name, amt, q, p, acts, more = {}) => ({ kind: 'ask', where, name, amt, q, p, acts, ...more });
const sure = (where, title, goes, stays, acts, perm = 1, note = '') => ({ kind: 'dialog', where, title, goes, stays, acts, perm, note });
const tell = (kind, where, title, p, acts, more = {}) => ({ kind, where, title, p, acts, ...more });
const RETRY = ['Try again'];
const PLACES = [
  { name: 'Home, inbox and today', cards: [
    ask('Home, a payment with a guess', 'Ramesh Kumar', '₹1,240.50', 'Groceries?', 'Yesterday, 9:42 pm · Your last 4 payments to Ramesh were groceries', ['Yes, groceries', 'Change', 'Split'], { left: '4 to answer', picks: ['Groceries', 'Food', 'Home', 'More'] }),
    ask('Home, no guess', 'UPI payment · slice', '₹107', 'What was it?', '3 Nov 2026, 10:23 pm · No guess yet', ['Pick a category', 'Split'], { left: '9 to answer', picks: ['Food', 'Travel', 'Shopping', 'More'] }),
    ask('Home, money without a message', 'HDFC Bank ••4821', '₹2,000', 'Went out without a message', 'Between 2 and 3 Dec · Balance check', ['Add it', 'Not now'], { verb: 'from' }),
    tell('note', 'Home, linked payments', '3 payments with Imran Khan', 'Count these as one? You paid ₹450 in all.', ['Count as one', 'Keep apart']),
    tell('banner', 'Home', 'SMS access is off', '', ['Turn on']), tell('banner', 'Home', 'Couldn’t check new messages', '', RETRY),
    tell('banner', 'Home', 'Get instant payment alerts', 'Turn on Notification access', ['Allow', 'Hide for 7 days']), tell('banner', 'Home', '2 split invites', '', ['See invites']),
    tell('note', 'Home, nothing yet', 'Nothing spent yet', 'Payments you make this month show here.'),
    sure('Inbox', 'Clear the inbox?', 'All notices in the inbox', 'Your payments', ['Clear all', 'Keep them'], 0), tell('note', 'Inbox, empty', 'All caught up', 'New notices show here.'),
    ask('Today', 'Spent today', '₹1,890', 'Against usual', '4 payments so far', [], { verb: '' }), tell('note', 'Calendar', 'Busiest day: 12 Dec', '₹8,420 in 6 payments', [], { name: 'December' }),
  ] },
  { name: 'One payment', cards: [
    ask('Payment page, not sorted yet', 'Swiggy', '₹243', 'What was it?', 'Today, 1:12 pm · HDFC ••4821', ['Choose category'], { picks: ['Food', 'Groceries', 'Shopping', 'More'] }),
    tell('note', 'Category sheet', 'Groceries?', 'Fincy’s guess for Ramesh Kumar, ₹640', ['Yes, groceries']),
    sure('Payment page, More', 'Delete this entry?', 'This entry, from every screen and total', 'All your other payments', ['Delete', 'Cancel']),
    sure('Payment page, with linked copies', 'Delete this entry?', 'This entry and the copies linked to it, from every screen and total', 'All your other payments', ['Delete', 'Cancel']),
    sure('Payment linked to a missing settle-up', 'Settle-up not found', 'The link to a settle-up that is no longer there', 'Your payment, counted in full again', ['Remove link', 'Cancel'], 0),
    tell('note', 'Linked payments', '2 sets of payments look like one', 'Your totals do not change until you say so.', ['Review them']), tell('note', 'Linked payments, done', 'Nothing to decide right now.', 'Fincy asks here when payments look like one.', ['See all payments']),
    tell('dialog', 'Deleting a payment that is split (a plain box today)', 'Delete its split first', 'This entry has a split. Delete the split, then delete the entry.', ['Open split', 'Cancel']),
    tell('note', 'All transactions, no match', 'No matches', 'Try another search or clear the filters.', ['Clear filters']),
  ] },
  { name: 'Popup over other apps', cards: [
    ask('Popup, change the category', 'Ramesh Kumar', '₹640', 'What was it?', 'Just now', ['Choose category'], { left: 'Fincy', picks: ['Groceries', 'Food', 'Home', 'More'] }), tell('note', 'Popup, saved', 'Saved as Groceries', '₹640 to Ramesh Kumar', ['Done', 'Open Fincy']),
    tell('note', 'Popup, signed out', 'Sign in to split', 'Your number is how friends find you.', ['Open Fincy', 'Not now']), tell('note', 'Popup, failed', 'That did not save', 'Your answer, Groceries for ₹640, is still here.', ['Try again', 'Close']),
  ] },
  { name: 'Splits', cards: [
    ask('Splits', 'Rohan Mehta', '₹1,240', 'Owes you', 'Across 2 groups', ['Settle up', 'History'], { verb: 'from' }), ask('Person page', 'Priya Nair', '₹350', 'You owe Priya', 'Goa trip', ['Settle up'], { verb: 'to' }),
    ask('Person not on Fincy', 'Kabir Shah', '₹810', 'Kabir owes you', 'Not on Fincy yet · +91 98••• ••111', ['Settle up', 'Invite'], { verb: 'from' }), ask('Splits overview', 'Lent this month', '₹3,420', '₹1,590 coming in', '₹350 going out', [], { verb: '' }),
    ask('Settle up, choose a payment', 'Received in December', '₹12,400', 'Free to use', '8 payments', [], { verb: '' }), tell('note', 'Invite', 'Split with me', 'Rohan Mehta · 12 Dec', ['Accept', 'Reject']), tell('note', 'Invite to a group', 'Join Goa trip', 'Priya Nair · 14 Dec', ['Accept', 'Reject']),
    sure('Split details', 'Delete this split?', 'The split, for everyone in it', 'Your own payments', ['Delete', 'Cancel']), sure('Split kept on this phone', 'Delete “Electricity” ₹810?', 'The split, from this phone only', 'Your own payments', ['Delete', 'Cancel']),
    sure('Settle-up details', 'Delete this settle-up?', 'The settle-up, for both of you. The balance changes back', 'Your payments. A linked one counts in full again', ['Delete', 'Cancel']), sure('Settle-up over several groups', 'Delete this settle-up?', 'The whole settle-up, in every group it covered, for both of you. The balances change back', 'Your payments. A linked one counts in full again', ['Delete', 'Cancel']),
    sure('Group settings', 'Remove Rohan?', 'Rohan, from this group', 'The group’s expenses', ['Remove', 'Cancel']), sure('Group settings', 'Leave Goa trip?', 'The group and its expenses, for you', 'The group, for everyone else', ['Leave', 'Cancel']),
    sure('Group settings', 'Delete Goa trip?', 'The group and all its expenses, for everyone', 'Your own payments', ['Delete', 'Cancel'], 1, 'This cannot be undone.'), sure('Person not on Fincy', 'Remove Kabir Shah?', 'Kabir Shah and their 3 entries on this phone', '', ['Remove', 'Cancel'], 1, 'This can’t be undone.'),
    tell('dialog', 'Split form', 'No share', 'Kabir has no share: they were added after the amounts were set.', ['Save without them', 'Change the split']), tell('note', 'Splits, empty', 'No open splits', 'Splits with friends show here.', ['New split']), tell('note', 'Invites, empty', 'No invites', 'Invites from your friends show here.'),
  ] },
  { name: 'Budgets', cards: [
    ask('Budgets', 'Overall', '₹18,400', 'Left this month', '₹26,600 of ₹45,000', [], { verb: '' }), ask('Budgets, first one', 'Suggested for everything', '₹45,000', 'a month', 'Based on 3 months of your spending', ['Set this budget', 'Choose another amount'], { verb: '' }),
    sure('Edit budget', 'Remove Food budget?', 'The limit', 'Your payments', ['Remove', 'Keep'], 0), tell('note', 'Budgets, empty', 'No budgets yet', 'Set a monthly limit and see what is left as you spend.', ['Set a budget']), tell('note', 'Budgets, failed', 'Budgets did not load', 'Your limits are safe.', RETRY),
  ] },
  { name: 'Insights', cards: [
    ask('Insights, received', 'Still with you', '₹21,300', 'You kept 38%', '₹56,000 came in in December', [], { verb: '' }), ask('Save more', 'Biggest saving', '₹1,850', 'a month', 'Food delivery, 14 orders', ['See the payments'], { verb: '' }),
    tell('note', 'Insights, empty', 'Nothing to show yet', 'Where your money went shows here once this month has spending.'), tell('note', 'Insights, failed', 'Insights did not load', 'Your payments are fine. This page is not.', RETRY), tell('note', 'Patterns, empty', 'No patterns yet', 'As you spend, Fincy learns your routines. When it spots one, it asks you here.'), tell('note', 'Save more, empty', 'Nothing to suggest yet', 'Fincy looks for habits in four weeks of your payments.'),
  ] },
  { name: 'Premium', cards: [
    tell('cover', 'Paywall', 'Fincy Premium', 'Yearly, billed once a year · Save 33%', ['Start 7-day free trial', 'Restore purchases']), tell('note', 'Trends, locked', 'Trends are on Premium', 'See a year of spending and your cash flow month by month.', ['See Premium']), tell('note', 'Recurring, locked', 'Recurring payments are on Premium', 'Fincy spots subscriptions and tells you what renews next.', ['See Premium']),
    tell('note', 'Budgets, locked', 'Category budgets are on Premium', 'Set a limit for food, travel and more, and watch each one fill up.', ['See Premium']), tell('note', 'Year, locked', 'Your year is on Premium', 'See each day of the last 7 months, under or over budget.', ['See Premium']), tell('note', 'Export, locked', 'Export is on Premium', 'Save your whole ledger as a CSV file for a spreadsheet.', ['See Premium']),
    tell('note', 'Old payments, locked', 'Older transactions', 'Free shows the last 3 months. Premium keeps your full history.', ['See Premium']), tell('note', 'Tips, locked', '3 more tips · ₹2,400 a month', 'Premium opens every tip and the payments behind it.', ['See Premium']), tell('banner', 'Paywall, bought', 'Premium is on.', '', ['Done']),
  ] },
  { name: 'Profile and settings', cards: [
    tell('banner', 'Settings', 'Gmail stopped sharing bank emails', '', ['Link again']), tell('note', 'Alerts', 'Know the moment you pay', 'Split it or change its category right from the alert. The message text never leaves this phone.'), tell('dialog', 'Payment alerts (a plain box today)', 'Read payment notifications', 'Fincy reads alerts from your bank and payment apps. The text of notifications never leaves your phone.', ['Allow notification access', 'Not now']),
    tell('dialog', 'Payment alerts, SMS (a plain box today)', 'Read new bank SMS for alerts', 'While payment alerts are on, Fincy reads new bank SMS in the background to tell you about new payments.', ['Continue', 'Not now']),
    tell('note', 'Security', 'Fincy is locked behind you', 'Use your phone’s screen lock to open it.', ['Turn lock off']), tell('note', 'Your data', 'A payment missing?', 'Fincy re-reads all your messages: SMS on this phone and your linked email.', ['Read again']),
    sure('Settings', 'Sign out?', 'Your Fincy data on this phone: payments, budgets, rules and settings', 'Your account and your splits, on our servers', ['Sign out', 'Stay signed in'], 1, 'Payments you added by hand or imported from a bank statement do not come back.'), sure('Settings', 'Sign out everywhere?', 'Your sign-in on every device, and your Fincy data on this phone', 'Your account and your splits, on our servers', ['Sign out of all devices', 'Stay signed in']),
    sure('Settings', 'Delete your account?', 'Your account, everything stored on our servers and the payments on this phone', 'Nothing. This cannot be undone', ['Verify and delete', 'Keep it'], 1, 'You will be asked to sign in again to confirm.'), sure('Email', 'Unlink Gmail?', 'Fincy’s access to your mail. Google is told to end it', 'Transactions already found, unless you choose to remove them', ['Unlink', 'Keep linked'], 0),
    sure('Rules', 'Forget this rule?', 'The rule for Ramesh Kumar. Its payments may ask again', 'Payments you sorted one by one', ['Forget', 'Keep'], 0), sure('Categories', 'Delete Snacks?', 'The subcategory Snacks', 'Its payments and rules, in Food', ['Delete', 'Cancel']), tell('dialog', 'Import a statement', 'This statement has a password', 'Banks often use your birth date or customer number. It is used once and not kept.', ['Open statement', 'Cancel']),
    tell('note', 'Statement read', 'Fincy missed 3 payments', '₹4,210 spent and not counted yet', ['Add 3 payments']), tell('note', 'Statement, failed', 'Fincy couldn’t read this statement', 'Try a statement PDF downloaded from your bank’s app or website.', ['Choose another PDF']), tell('cover', 'Account deleted', 'Account deleted. Go well.', 'Your account and everything on our servers are deleted, and the payments on this phone are cleared.', ['Back to the start']),
  ] },
  { name: 'First steps and lock', cards: [
    tell('cover', 'Sign in', 'See where your money goes', 'Fincy reads your bank messages on this phone.', ['Continue']), tell('cover', 'SMS access', 'Your messages stay on this phone.', 'It ignores personal messages and one-time passwords (OTPs).', ['Allow SMS access', 'Not now']), tell('note', 'Code', 'Enter the code', 'Sent to +91 98••• ••210'), ask('Practice card', 'Example: Ramesh Kumar', '₹640', 'Groceries?', 'Yesterday, 9:42 pm · Your last 4 payments to Ramesh were groceries', ['Yes, groceries', 'Change', 'Split'], { picks: ['Groceries', 'Food', 'Home', 'More'] }),
    tell('note', 'Notification access', 'You paid ₹180 to a tea stall', 'Example, from a payment app'), tell('cover', 'Lock screen', 'Welcome back', 'Use your phone’s screen lock to continue.', ['Unlock']),
  ] },
  { name: 'Short messages and errors', cards: [
    tell('toast', 'After sorting', 'Saved as Groceries', '', ['Undo']), tell('toast', 'After a settle-up', 'Settle-up removed', ''), tell('toast', 'After removing a budget', 'Budget removed', '', ['Undo']), tell('toast', 'When saving fails', 'Could not save that. Try again.', ''),
    tell('note', 'Any list, failed', 'Could not load your transactions', 'Something went wrong reading the data on this phone.', RETRY), tell('note', 'No internet', 'Could not load your splits', 'Check your connection and try again.', RETRY), tell('note', 'Fincy cannot start', 'Fincy can’t unlock your data', 'Your phone’s secure storage didn’t respond. Unlock your phone, then try again.', ['Try again', 'Start fresh']),
    sure('Fincy cannot start', 'Start fresh?', 'Your current data. It can’t be opened again', '', ['Start fresh', 'Cancel'], 1, 'Transactions from SMS are imported again where your phone allows it.'), tell('note', 'Page not found', 'Page not found', 'That screen does not exist.', ['Go home']),
  ] },
];
