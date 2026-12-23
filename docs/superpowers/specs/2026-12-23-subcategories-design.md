# Subcategories: design

**Approved by the owner on 2026-12-23** (in chat, "Build it"). The builder's calls are marked (call).

## Why

A payment can be put in Transport, but the user cannot say it was an auto, a cab or a bike taxi. Fincy needs a second layer under each spending category.

## Goals

- A payment has a category and, optionally, one subcategory of it.
- Tapping a category that has subcategories opens them as chips in place: "Just {category}" first, then the subcategories, then "+ Add". A category with none is picked at once, as today.
- "Yes" on a Just paid card stays one tap. "Always for this payee" remembers the subcategory too.
- Users add their own subcategories (name only) and can rename or delete them.
- Fincy fills a subcategory only when it is sure (a metro operator is Metro). Uber sells cab, auto and bike rides, so it stays plain Transport.
- Shown as "Transport · Auto" on the payment page and in lists; a filter in Transactions; a split inside the category breakdown.

## Non-goals

- No subcategories for income. No budgets per subcategory.
- No learning of subcategories from shop words or patterns.
- Totals, budgets, comparisons and past numbers do not move.
- A subcategory never leaves the phone: the UPI registry takes only the main category.

## Approaches

1. **A separate nullable subcategory column beside the category (picked).** Everything that sums by category is untouched.
2. Joined keys (`transport/auto`) stored as the category: every total, budget and rule would have to split them.
3. Auto and Cab as main categories: splits the Transport total.

## Behaviour details

- Column `subcategory` (null = none) on `txn_classification`, `category_rules` and `user_decisions`; table `custom_subcategories`. Schema v15.
- In memory a pick travels as one string, `transport/auto` (call): pickers, answers and labels already pass one category string. It is split at the engine's entry points and never stored.
- An explicit "Just Transport" on a payment or a payee wins over a merchant's subcategory.
- Picking another subcategory of the category a payment is already sorted into is a change, not a confirmation.
- A subcategory applies only while its category is the one chosen. An unknown or deleted one shows as the plain category.
- Deleting a user's subcategory leaves its payments and rules in the plain category. Deleting a user's category deletes its subcategories.
- Names follow the custom category rules: 1 to 24 characters, unique ignoring case within the parent, built-in labels included.
- Adding the first subcategory to a category that has none (Gifts, Cash, a user's own category) is done in Settings › Categories (call).
- Search in a picker also finds subcategories: "auto" lists "Transport · Auto" and picks it in one tap (call).
- CSV gets a `Subcategory` column right after `Category` (call).

## Built-in subcategories

| Category | Subcategories |
|---|---|
| food | delivery Delivery, restaurant Restaurant, cafe Cafe, snacks Snacks & sweets |
| groceries | quick_delivery Quick delivery, fruit_veg Fruit & vegetables, dairy Milk & dairy, meat_fish Meat & fish |
| transport | auto Auto, cab Cab, bike_taxi Bike taxi, metro Metro, bus Bus, train Train, parking_toll Parking & toll, rental Rental |
| fuel | petrol Petrol, diesel Diesel, cng CNG, ev_charging EV charging |
| shopping | clothes Clothes & shoes, electronics Electronics, home Home, jewellery Jewellery, online Online |
| rent | house House rent, pg_hostel PG & hostel, maintenance Maintenance, deposit Deposit |
| utilities | electricity Electricity, water Water, gas Gas |
| subscriptions | video Video, music Music, apps Apps & software, news News & reading |
| entertainment | movies Movies, games Games, events Events, outings Outings |
| travel | flights Flights, hotels Hotels, train Train, bus Bus, tours Tours |
| health | doctor Doctor, medicine Medicine, tests Tests, hospital Hospital |
| investments | mutual_funds Mutual funds, stocks Stocks, gold Gold, deposits Deposits |
| phone_internet | mobile Mobile, broadband Broadband, tv TV & DTH |
| education | fees Fees, courses Courses, books Books |
| personal_care | salon Salon, spa Spa, cosmetics Cosmetics |
| fitness | gym Gym, sports Sports, yoga Yoga |
| home_care | repairs Repairs, furniture Furniture, appliances Appliances |
| household_help | maid Maid, cook Cook, laundry Laundry |
| vehicle | service Service, wash Wash, parts Parts |
| kids | school School, toys Toys, childcare Childcare |
| pets | food Food, vet Vet, grooming Grooming |
| insurance | health Health, life Life, vehicle Vehicle |
| loan_emi | home Home loan, vehicle Vehicle loan, personal Personal loan, card Card EMI |
| taxes_fees | income_tax Income tax, bank_charges Bank charges, fines Fines |

None for personal_transfer, gifts, donations, cash and other. The categories from `phone_internet` down come with decision #222 (`feat/more-categories`), so this branch builds on it.
