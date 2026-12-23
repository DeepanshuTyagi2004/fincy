// Sample month. Every figure on the screen is worked out from these rows. Amounts are paise.
const TODAY = 23, DAYS = 31, FIRST_WEEKDAY = 1; // Tuesday 1 December 2026, Monday = 0
const NOVEMBER_SO_FAR = 5175000;
const LOGOS = '../../../mobile/assets/merchants/logos/full/';
const SHOPS = {
  swiggy: ['Swiggy', 'Food', 'swiggy.png'], zomato: ['Zomato', 'Food', 'zomato.png'], chaayos: ['Chaayos', 'Food', 'chaayos.png'],
  dominos: ["Domino's", 'Food', 'dominos.png'], blinkit: ['Blinkit', 'Groceries', 'blinkit.svg'], zepto: ['Zepto', 'Groceries', 'zepto.png'],
  dmart: ['DMart', 'Groceries', 'dmart.png'], uber: ['Uber', 'Transport', 'uber.png'], rapido: ['Rapido', 'Transport', 'rapido.png'],
  amazon: ['Amazon', 'Shopping', 'amazon.svg'], myntra: ['Myntra', 'Shopping', 'myntra.png'], netflix: ['Netflix', 'Subscriptions', 'netflix.svg'],
  spotify: ['Spotify', 'Subscriptions', 'spotify.svg'], airtel: ['Airtel', 'Bills', 'airtel.png'], bescom: ['BESCOM', 'Bills', 'bescom.png'],
  apollo: ['Apollo Pharmacy', 'Health', 'apollo.png'], bms: ['BookMyShow', 'Entertainment', 'bookmyshow.png'], cult: ['Cult.fit', 'Health', 'cultfit.png'],
};
// Pigments: [deep, bright]. The only colour Fincy adds. No teal.
const PIGMENT = {
  Food: ['#e8340c', '#ff9a5c'], Groceries: ['#f04e00', '#ffb02e'], Transport: ['#1f3dff', '#8fb4ff'], Shopping: ['#d6124f', '#ff8fb0'],
  Bills: ['#b87900', '#ffd45e'], Rent: ['#8c1420', '#f0606a'], Health: ['#c2185b', '#ffa1a1'], Entertainment: ['#a01bd1', '#f29bff'],
  Subscriptions: ['#5b21e6', '#b79bff'], Personal: ['#3d3bd1', '#c7a6ff'], Linked: ['#5b21e6', '#ff9ec4'], Balance: ['#c4103f', '#ffb27a'],
};
const CATEGORIES = ['Food', 'Groceries', 'Transport', 'Shopping', 'Bills', 'Rent', 'Health', 'Entertainment', 'Subscriptions', 'Personal'];

const spent = `
1 9:05 am|Suresh Rao|1400000|Rent
1 1:20 pm|swiggy|28600
1 7:48 pm|uber|21200
2 8:52 am|rapido|8400
2 1:14 pm|chaayos|19500
2 9:10 pm|blinkit|64200
3 8:49 am|rapido|8900
3 6:30 pm|airtel|79900
3 9:31 pm|zomato|41800
4 1:05 pm|swiggy|24900
4 8:22 pm|bms|78000
4 11:16 pm|uber|32600
5 11:30 am|dmart|214050
5 4:45 pm|Meena Tailor|45000|Shopping
5 9:02 pm|dominos|68700
6 10:20 am|zepto|38600
6 7:15 pm|amazon|129900
7 8:51 am|rapido|8600
7 1:12 pm|swiggy|23100
8 8:55 am|uber|18400
8 7:40 pm|bescom|126400
9 1:08 pm|chaayos|17200
9 6:05 pm|Riya Shah|140000|Personal
9 9:22 pm|blinkit|49100
10 8:48 am|rapido|9100
10 1:16 pm|zomato|31400
11 7:02 pm|apollo|56300
11 10:41 pm|uber|28700
12 11:12 am|zepto|44500
12 3:36 pm|myntra|249800
12 6:20 pm|chaayos|32400
12 10:05 pm|zomato|87600
13 10:48 am|Farm Fresh Veg|36000|Groceries
13 8:30 pm|netflix|64900
14 8:50 am|rapido|8800
14 1:10 pm|swiggy|26300
15 9:00 am|cult|149900
15 1:22 pm|chaayos|15800
15 9:14 pm|blinkit|53700
16 8:53 am|uber|19600
16 1:09 pm|swiggy|21900
17 8:47 am|rapido|9200
17 7:26 pm|spotify|11900
17 9:40 pm|zomato|38200
18 1:18 pm|chaayos|18700
18 8:55 pm|dominos|74300
18 11:32 pm|uber|34900
19 12:10 pm|dmart|168500
19 5:15 pm|amazon|89900
19 9:20 pm|swiggy|61200
20 10:30 am|zepto|41600
20 1:45 pm|Lakshmi Stores|52000|Groceries
21 8:52 am|rapido|8700
21 1:11 pm|swiggy|25400
21 8:18 pm|Sunrise Tuition|66000|
22 8:49 am|uber|17800
22 1:15 pm|chaayos|16900
22 6:12 pm|Imran Khan|35000|
22 9:42 pm|Ramesh Kumar|64000|
23 8:51 am|rapido|9300
23 11:04 am|blinkit|38700
23 1:12 pm|swiggy|24300
23 5:30 pm|uber|23700`;
const received = `
1 10:02 am|Northwind Pay|8500000|Salary
9 11:40 am|Riya Shah|200000|From a person
14 4:18 pm|myntra|129900|Refund
19 8:05 pm|Karan Mehta|64000|From a person`;

function read(text, kind) {
  return text.trim().split('\n').map((line, i) => {
    const [when, who, amount, category] = line.split('|');
    const space = when.indexOf(' ');
    const shop = SHOPS[who];
    return { id: kind[0] + i, kind, day: +when.slice(0, space), time: when.slice(space + 1), name: shop ? shop[0] : who,
      logo: shop && shop[2], category: category ?? shop[1], amount: +amount };
  });
}
const PAYMENTS = [...read(spent, 'spent'), ...read(received, 'received')];
