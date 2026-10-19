// Runs the website's checklist builder on a few sample plans and saves what it makes, so the
// app's test (test/checklist_parity_test.dart) can check the Dart port builds the same items.
//
//   node tools/gen_checklist_fixture.js ../WebSite/assets/js/travel-checklist.js ../WebSite/assets/data/holiday-example.json
const fs = require('fs');
const path = require('path');

const window = {};
new Function('window', fs.readFileSync(process.argv[2], 'utf8'))(window);
const example = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));

const clone = (o) => JSON.parse(JSON.stringify(o));
const plans = {};
plans.example = example;

// A family in winter in Switzerland from the UK, with an infant, a toddler and a teen.
const winter = clone(example);
winter.trip = { ...winter.trip, destinations: ['Zurich', 'Zermatt'], adults: 1, children: 3, childAges: ['infant', 'toddler', 'teen'], class: 'Luxury', days: 12, startDate: '2027-01-10' };
winter.places = [{ name: 'Zurich', country: 'Switzerland', lat: 47.37, lng: 8.54 }];
winter.fromPlace = { name: 'London', country: 'United Kingdom', lat: 51.5, lng: -0.12 };
winter.visa = [{ country: 'Switzerland', requirement: 'ETIAS travel authorisation', processing: '4 days' }];
winter.climate = { lowC: -4, highC: 2, rain: 'medium', snow: true };
winter.itinerary = [{ day: 1, title: 'Ski day', morning: 'Ski lessons', afternoon: 'Hot spring spa', evening: 'Taxi to dinner' }];
winter.packing = [{ category: 'Kids', item: 'Kids ski helmet', why: 'Required on slopes' }, { category: 'Documents', item: 'Swiss Travel Pass', why: 'Trains' }];
plans.winter = winter;

// A budget beach trip to Bali from the USA with two children, weather only from a tip.
const beach = clone(example);
beach.trip = { destinations: ['Bali'], adults: 2, children: 2, childAges: ['child'], class: 'Budget', days: 6, startDate: '2027-07-01' };
beach.places = [{ name: 'Ubud', country: 'Indonesia', lat: -8.5, lng: 115.26 }];
beach.fromPlace = { name: 'Los Angeles', country: 'United States', lat: 34, lng: -118 };
beach.visa = [{ country: 'Indonesia', requirement: 'Visa on arrival', processing: 'On arrival' }];
delete beach.climate;
beach.tips = [{ title: 'Weather', text: 'Dry season, about 24 to 31°C with the odd shower.' }];
beach.flights = [{ duration: '18h 30m' }];
beach.itinerary = [{ day: 1, title: 'Beach', morning: 'Snorkel at the reef', afternoon: 'Temple visit', evening: 'Night market and boat ride' }];
beach.packing = [];
beach.budget = { estimatedTotal: 4200 };
plans.beach = beach;

// Almost nothing known: no places, no weather, no flights.
plans.bare = { trip: { destinations: ['Somewhere new'] } };

const out = {};
for (const [k, p] of Object.entries(plans)) {
  const b = window.NestiyChecklist.build(p);
  out[k] = {
    plan: p,
    groups: b.groups.map((g) => ({ name: g.name, items: g.items.map((i) => ({ key: i.key, text: i.text, why: i.why, shop: i.shop })) })),
    facts: b.facts.map((f) => f.text),
    who: b.who,
    days: b.days,
    home: b.home,
    stores: b.stores.map((s) => s.name),
  };
}
fs.writeFileSync(path.join(__dirname, '..', 'test', 'fixtures', 'checklist_expected.json'), JSON.stringify(out, null, 1));
console.log('test/fixtures/checklist_expected.json:', Object.keys(out).map((k) => k + ' ' + out[k].groups.reduce((n, g) => n + g.items.length, 0) + ' items').join(', '));
