// Shared sample data on top of ../data.js. Amounts are paise. Use these, never invent a second set of figures.
const ME = { name: 'Aarav Mehta', first: 'Aarav', phone: '+91 98•••• 4417', email: 'aarav@example.com' };
const CATEGORY_ICONS = { Food: 'food', Groceries: 'cart', Transport: 'car', Shopping: 'bag', Bills: 'bolt', Rent: 'key', Health: 'heart', Entertainment: 'ticket', Subscriptions: 'repeat', Personal: 'person' };
// Positive: they owe you. Total owed to you 2,150; you owe 480; net 1,670.
const PEOPLE = {
  riya: { name: 'Riya Shah', net: 110000 }, karan: { name: 'Karan Mehta', net: 64000 }, neha: { name: 'Neha Jain', net: 41000 },
  dev: { name: 'Dev Patel', net: -48000 }, meera: { name: 'Meera Nair', net: 0 }, sana: { name: 'Sana Ali', net: 0 },
};
const GROUPS = {
  flat: { name: 'Flat 12B', people: ['karan', 'neha'], net: 105000, icon: 'home' },
  goa: { name: 'Goa trip', people: ['riya', 'dev', 'meera'], net: 62000, icon: 'sun' },
  office: { name: 'Office lunch', people: ['sana', 'dev'], net: 0, icon: 'food' },
};
const SPLITS = [
  { id: 'dinner', group: 'goa', title: 'Beach shack dinner', day: 20, total: 440000, by: 'You', share: 110000, note: 'Riya still owes ₹1,100' },
  { id: 'cab', group: 'goa', title: 'Airport cab', day: 18, total: 192000, by: 'Dev Patel', share: 48000, note: 'You owe Dev ₹480' },
  { id: 'power', group: 'flat', title: 'Electricity', day: 8, total: 192000, by: 'You', share: 64000, note: 'Karan still owes ₹640' },
  { id: 'veg', group: 'flat', title: 'Weekly vegetables', day: 13, total: 123000, by: 'You', share: 41000, note: 'Neha still owes ₹410' },
];
const BUDGETS = [['Food', 1200000], ['Groceries', 800000], ['Transport', 350000], ['Shopping', 500000]].map(([category, limit]) => ({ category, limit }));
const RECURRING = [
  { name: 'Rent, Suresh Rao', category: 'Rent', amount: 1400000, next: '1 Jan' }, { name: 'Airtel', logo: 'airtel.png', category: 'Bills', amount: 79900, next: '3 Jan' },
  { name: 'BESCOM', logo: 'bescom.png', category: 'Bills', amount: 126400, next: '8 Jan', about: true }, { name: 'Netflix', logo: 'netflix.svg', category: 'Subscriptions', amount: 64900, next: '13 Jan' },
  { name: 'Cult.fit', logo: 'cultfit.png', category: 'Health', amount: 149900, next: '15 Jan' }, { name: 'Spotify', logo: 'spotify.svg', category: 'Subscriptions', amount: 11900, next: '17 Jan' },
];
const MONTHS = [['Jul', 4821000], ['Aug', 5294000], ['Sep', 4478000], ['Oct', 6132000], ['Nov', 5889000]];
const BANKS = [{ name: 'HDFC Bank', end: '4821', kind: 'Savings', balance: 6428050 }, { name: 'slice', end: '0937', kind: 'Savings', balance: 812000 }, { name: 'ICICI Bank', end: '7710', kind: 'Credit card', balance: null }];

const spentRows = PAYMENTS.filter(p => p.kind === 'spent'), gotRows = PAYMENTS.filter(p => p.kind === 'received');
const add = rows => rows.reduce((t, p) => t + p.amount, 0);
const SPENT = add(spentRows), RECEIVED = add(gotRows);
MONTHS.push(['Dec', SPENT]);
/** [{category, amount, share 0-1, count}], biggest first. Unsorted payments have category ''. */
const BY_CATEGORY = [...new Set(spentRows.map(p => p.category))].map(category => {
  const rows = spentRows.filter(p => p.category === category);
  return { category, amount: add(rows), share: add(rows) / SPENT, count: rows.length };
}).sort((a, b) => b.amount - a.amount);
const spentOn = category => BY_CATEGORY.find(c => c.category === category)?.amount ?? 0;
const DAY_NAMES = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const dayName = day => DAY_NAMES[(FIRST_WEEKDAY + day - 1) % 7];
const dayTotal = day => add(spentRows.filter(p => p.day === day));
