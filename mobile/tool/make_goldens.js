// Runs the message code of the web CRM and writes its output, so that test/msgs_test.dart can compare.
// Usage: TZ=Asia/Kolkata node tool/make_goldens.js <folder of the live web CRM>
const fs = require('fs'), vm = require('vm'), dir = process.argv[2];
const idx = fs.readFileSync(dir + '/index.html', 'utf8'), buy = fs.readFileSync(dir + '/buyers.html', 'utf8');
const cut = (t, a, b) => { const i = t.indexOf(a), j = t.indexOf(b, i); if (i < 0 || j < 0) throw Error('not found: ' + a); return t.slice(i, j) };
const line = (t, a) => cut(t, a, '\n');
const NOW = Date.parse('2026-12-31T12:00:00+05:30');
const RealDate = Date; class D extends RealDate { constructor(...a) { a.length ? super(...a) : super(NOW) } static now() { return NOW } }
const team = `var window={},ME={name:'Priyanka Test'},PF={f1:{name:'Atul Test'}};window.__prof=()=>PF;const ph10=s=>String(s||'').replace(/\\D/g,'').slice(-10);
${cut(idx, 'var WAPR=[]', "var W=null;")} var W=null;${cut(idx, 'function text(){', 'function tlist()')}
this.out=(c,k,props,n)=>{WAPR=props;WAENQ=n||{};W={c,k};return text()};`;
const T = {}; vm.runInNewContext(team, Object.assign(T, { Date: D }));
const admin = `let PR=[];const P=id=>PR.find(p=>p.id==id);const today=()=>'2026-12-31';const rs=n=>{n=+n;if(!n)return '';return n>=1e7?'₹'+(n/1e7).toFixed(2).replace(/\\.?0+$/,'')+' Cr':'₹'+(n/1e5).toFixed(2).replace(/\\.?0+$/,'')+' L'};
${cut(buy, 'const PROJ=[', '/* ---------- WhatsApp templates')} this.PROJ=PROJ;
this.out=(k,b,props)=>{PR=props;const p=P(b.property_id),nm=b.buyer_name&&!/^buyer$/i.test(b.buyer_name)?b.buyer_name.split(' ')[0]:'';return pitch(p,nm,b.source,b)};`;
const A = {}; vm.runInNewContext(admin, Object.assign(A, { Date: D }));
if (process.argv[3] == 'proj') {
  const q = t => JSON.stringify(t).replace(/\$/g, '\\$');
  console.log('final _projects = <_Proj>[\n' + A.PROJ.map(x => `  _Proj(RegExp(r'${x.re.source}', caseSensitive: false), const [\n${x.hl.map(t => '    ' + q(t) + ',\n').join('')}  ], const [\n${x.am.map(t => '    ' + q(t) + ',\n').join('')}  ]),\n`).join('') + '];');
  process.exit();
}
const base = { status: 'Available - Sale', intent: 'Sale', ptype: 'Flat', bhk: '2 BHK', city: 'Pune' };
const props = [
  { ...base, id: 'ED-901', project: 'Rahul Downtown', locality: 'Tathawade', price: 8900000, carpet: 751, floor_no: '7', total_floors: '25', furnishing: 'Semi Furnished', baths: '2', balconies: '1', tour_url: 'https://example.com/t', portal_status: '99acres: Live | Magicbricks: Live|Housing: pending', plan: 'Premium', owner_name: 'Test Owner', details: { maps: 'https://example.com/m', parking: ['1 covered car'], facing: 'East', amenities: ['Gym', 'Pool'], usp: 'Corner flat' } },
  { ...base, id: 'ED-902', project: 'Plain Heights', locality: 'Baner', price: 12500000, sqft: 1010.5, builtup: 1200, ptype: 'Row House', landmark: 'City Mall', reel_url: 'https://example.com/r', video_url: 'https://example.com/v', portal_status: '99acres: Live', plan: 'Platinum', owner_name: '', details: { amenities: ['Lift'] } },
  { ...base, id: 'ED-903', project: 'Rent Court', locality: 'Wakad', status: 'Available - Rent', intent: 'Rent', rent: 125000, details: null, portal_status: '' },
  { ...base, id: 'ED-904', project: 'Direct Park', locality: 'Kharadi', price: 7150000, carpet: 640, floor_no: '3', total_floors: '9', furnishing: 'Unfurnished', plan: 'Direct Connect', owner_name: 'Dc Owner', portal_status: 'A: Live|B: Live|C: Live', tour_url: 'https://example.com/d', details: { facts: ['Near metro', '', 'East facing'], dc: { live_at: 'x' } } },
  { ...base, id: 'ED-905', project: 'Both Towers', locality: 'Hadapsar', price: 5000000, rent: 21000, intent: 'Both', carpet: 500, details: {} }];
const buyers = [
  { buyer_name: 'Rahul Sawant', source: 'Housing.com', visit_at: '2027-01-02T15:30:00+05:30', lead_date: '2026-12-05', remarks: '' },
  { buyer_name: 'Buyer', source: 'Website', visit_at: null, lead_date: '2026-09-15', remarks: 'Matched buyer (enquired on X)', requirement: 'on rent' }];
const leads = [
  { name: 'Suresh Patil', bhk: '2 BHK', locality: 'Baner', property: 'Blue Bells', fe_id: 'f1', meeting_date: '2027-01-04', meeting_time: '16:05:00' },
  { name: '', bhk: '', locality: '', property: '', fe_id: null, meeting_date: '', meeting_time: null }];
const out = [];
for (const b0 of buyers) for (const pid of [...props.map(p => p.id), null]) {
  const b = { ...b0, property_id: pid };
  for (const k of ['details', 'noans', 'fu', 'visit', 'remind', 'missed', 'after', 'price', 'last', 'thanks']) out.push({ t: 'b', k, b, text: T.out({ t: 'b', b }, k, props) });
  out.push({ t: 'a', k: 'details', b, text: A.out('details', b, props) });
}
for (const l of leads) for (const k of ['first', 'after', 'nr', 'svc', 'fu', 'meetc', 'meetr', 'meetd', 'ni', 'welcome']) for (const p of [null, props[0], props[3]]) out.push({ t: 'o', k, l, pid: p && p.id, text: T.out({ t: 'o', l, p }, k, props) });
for (const p of [null, ...props]) for (const n of [1, 7]) for (const k of ['nol', 'enq', 'vis', 'arr', 'fb', 'offer', 'wk', 'price', 'refresh']) out.push({ t: 'd', k, l: leads[0], pid: p && p.id, n: p ? n : 0, text: T.out({ t: 'd', l: leads[0], p }, k, props, p ? { [p.id]: n } : {}) });
fs.writeFileSync(__dirname + '/../test/goldens.json', JSON.stringify({ props, cases: out }));
console.log(out.length + ' texts');
