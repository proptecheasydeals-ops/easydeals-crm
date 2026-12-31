import 'core.dart';

// WhatsApp texts. Wording is the same as in the web CRM (index.html and buyers.html);
// test/msgs_test.dart compares every text with the output of the web code.

const sign = 'Regards,\nTeam Easy Deals';
const _sgn = '\n\n$sign';

Map<String, dynamic> _det(Rec p) => p['details'] is Map ? Map<String, dynamic>.from(p['details'] as Map) : {};
List _list(dynamic v) => v is List ? v : const [];
bool isDC(Rec? p) => p != null && p['plan'] == 'Direct Connect';
bool isRent(Rec p) => RegExp('rent', caseSensitive: false).hasMatch(s(p['status'])) || p['intent'] == 'Rent';
bool isMatched(Rec b) => RegExp('^Matched buyer', caseSensitive: false).hasMatch(s(b['remarks']));
bool isSold(Rec p) => s(p['status']).toLowerCase().startsWith('sold');
String _lakh(dynamic price) => rs(price).replaceFirst(RegExp(r' L$'), ' Lakh');
String _type(Rec p) => has(p['ptype']) && p['ptype'] != 'Flat' ? s(p['ptype']) : 'Flat';
String _plain(dynamic v) => v is num ? nn(v) : s(v);

bool _rentWords(Rec b) => RegExp(r'\b(rent|rental|lease)\b', caseSensitive: false).hasMatch(s(b['requirement']));

/// Direct Connect buyers are asked for a YES, not for a site visit.
bool dcLead(Rec b, Rec? p) => isDC(p) && !isRent(p!) && !(p['intent'] == 'Both' && _rentWords(b));

bool dcLive(Rec p) {
  final c = _det(p)['dc'];
  if (c is! Map || !has(c['live_at']) || has(c['paused_at'])) return false;
  if (!s(p['status']).toLowerCase().startsWith('available')) return false;
  final till = s(p['service_till']);
  return till.isEmpty || till.substring(0, 10).compareTo(today()) >= 0;
}

String pShort(Rec p) {
  final sale = !isRent(p);
  final price = sale && (numOf(p['price']) ?? 0) != 0
      ? ' · ${_lakh(p['price'])}'
      : (numOf(p['rent']) ?? 0) != 0
          ? ' · ₹${inr(p['rent'])}/month'
          : '';
  return '${[p['bhk'], _type(p)].where(has).join(' ')} · ${s(p['project'])}${has(p['locality']) ? ', ${p['locality']}' : ''}$price';
}

List<String> _pLoc(Rec p) => [
      if (has(_det(p)['maps'])) '📍 Location: ${_det(p)['maps']}' else '📍 ${[p['project'], p['locality']].where(has).join(', ')}',
      if (has(p['landmark'])) '🧭 Near ${p['landmark']}',
    ];
List<String> _pMedia(Rec p) => [
      if (has(p['reel_url'])) '📱 Reel: ${p['reel_url']}',
      if (has(p['tour_url'])) '🎥 Virtual tour: ${p['tour_url']}',
      if (has(p['video_url'])) '▶️ YouTube: ${p['video_url']}',
    ];

const _noProp =
    'Thank you for your property enquiry with Easy Deals. Could you please tell us which property you enquired about, so that we can share its details?';

String _extra(Rec p) {
  final d = _det(p);
  return [
    if (_list(d['parking']).isNotEmpty) '🚗 ${_list(d['parking']).map((x) => s(x).replaceFirst(RegExp(r' car$'), ' parking')).join(', ')}',
    if (has(d['facing'])) '🧭 ${d['facing']} facing',
  ].join(' · ');
}

/// Property details, as the team (telecaller / field executive) sends them.
String pitchTeam(Rec? p, String name) {
  final hi = 'Hello${name.isEmpty ? '' : ' $name'},';
  if (p == null) return '$hi\n$_noProp$_sgn';
  final d = _det(p), sale = !isRent(p), l = <String>[hi];
  l.add('Thank you for your enquiry. Here are the details of the property:');
  l.add('');
  l.add('🏡 *${[p['bhk'], _type(p)].where(has).join(' ')} for ${sale ? 'Sale' : 'Rent'}*');
  l.add('🏢 ${s(p['project'])}${has(p['locality']) ? ', ${p['locality']}' : ''}');
  if (sale && (numOf(p['price']) ?? 0) != 0) {
    l.add('💰 ${_lakh(p['price'])}');
  } else if ((numOf(p['rent']) ?? 0) != 0) {
    l.add('💰 ₹${inr(p['rent'])} per month');
  }
  final area = (numOf(p['carpet']) ?? 0) != 0 ? p['carpet'] : p['sqft'];
  final sp = [if (has(area)) 'Carpet ${_plain(area)} sqft', if (has(p['builtup'])) 'Built-up ${_plain(p['builtup'])} sqft'].join(' · ');
  if (sp.isNotEmpty) l.add('📐 $sp');
  if (has(p['floor_no'])) l.add('🏬 Floor ${p['floor_no']}${has(p['total_floors']) ? ' of ${p['total_floors']}' : ''}');
  final bath = numOf(p['baths']) ?? 0, bal = numOf(p['balconies']) ?? 0;
  final fe = [
    if (has(p['furnishing'])) p['furnishing'],
    if (has(p['baths'])) '${p['baths']} bathroom${bath > 1 ? 's' : ''}',
    if (has(p['balconies'])) '${p['balconies']}${bal > 1 ? ' balconies' : ' balcony'}',
  ].join(' · ');
  if (fe.isNotEmpty) l.add('🛋 $fe');
  final ex = _extra(p);
  if (ex.isNotEmpty) l.add(ex);
  if (_list(d['amenities']).isNotEmpty) l.add('✨ ${_list(d['amenities']).take(6).join(', ')}');
  if (has(d['usp'])) l.add('⭐ ${d['usp']}');
  if (has(p['landmark'])) l.add('📍 Near ${p['landmark']}');
  final md = [
    if (has(p['reel_url'])) '📱 Instagram Reel: ${p['reel_url']}',
    if (has(p['tour_url'])) '🎥 Virtual tour: ${p['tour_url']}',
    if (has(p['video_url'])) '▶️ YouTube: ${p['video_url']}',
  ];
  if (md.isNotEmpty) l.addAll(['', ...md]);
  l.addAll(['', 'Would you like to schedule a site visit? Please reply with a convenient day and time.', '', 'Regards,', 'Team Easy Deals']);
  return l.join('\n');
}

class _Proj {
  final RegExp re;
  final List<String> hl, am;
  const _Proj(this.re, this.hl, this.am);
}

// Highlights of known projects.
final _projects = <_Proj>[
  _Proj(RegExp(r'rahul\s*downtown', caseSensitive: false), const [
    "🛣 Mumbai-Bangalore Highway is about 200 m away",
    "💻 Close to Hinjewadi IT Park, with expressway connectivity",
    "🏫 Podar International School (Wakad) and 🏥 Good Morning Hospital nearby",
    "✅ MahaRERA registered (P52100050682 / P52100045552)",
  ], const [
    "🏊 Swimming pool, club house & gymnasium",
    "🎾 Tennis / multipurpose court, party lawn & indoor games",
    "🧘 Yoga & meditation zone, children's play area",
    "🔒 24x7 security with CCTV, power backup, piped gas",
    "🚗 Basement & podium parking",
    "🌳 70% open area across a 6-acre campus",
  ]),
  _Proj(RegExp(r'crown\s*greens', caseSensitive: false), const [
    "💻 Rajiv Gandhi IT-BT Park (MIDC Phase 2), Hinjewadi",
    "🏫 Ryan International Academy about 3 km away",
    "🏥 Orbit Wellness Shatayu Hospital nearby",
    "🚇 Proposed Hinjewadi metro station nearby",
    "✅ Ready to move · MahaRERA registered (P52100001864)",
  ], const [
    "🏊 Swimming pool & gymnasium",
    "🌿 Landscaped garden, children's play area & community hall",
    "🔒 CCTV surveillance, security personnel & intercom",
    "⚡ Power backup & 24x7 water supply",
    "🔥 Piped gas, fire fighting systems & rainwater harvesting",
    "🚗 Car parking & lifts",
  ]),
  _Proj(RegExp(r'teerth\s*avila', caseSensitive: false), const [
    "📍 Near Sus Chowk, Vidya Valley School Road, Sus (Pashan-Sus Road)",
    "🛣 Mumbai-Bangalore Highway about 2.5 km away",
    "🏗 By Teerth Developers · 5.5-acre project with 4 towers",
    "✅ Ready to move · MahaRERA registered (P52100034662)",
  ], const [
    "🏊 Swimming pool & gymnasium",
    "🧘 Yoga zone & indoor games",
    "🌿 Landscaped garden & kids' play area",
    "🔒 CCTV surveillance",
    "⚡ EV charging provision",
    "🛗 Lifts · 25+ amenities in all",
  ]),
  _Proj(RegExp(r'chandrakant', caseSensitive: false), const [
    "📍 Narhe, on the main road with everything nearby",
    "🛣 About 5 minutes from Navale Bridge",
    "🏥 Navale Hospital about 2 minutes away",
    "🏫 Aaryans World School about 1.2 km away",
    "🔝 Top-floor home with spacious rooms",
    "🏠 Always in demand for rent – main-road location with all amenities close by",
    "✅ Ready to move-in · established 5-storey building",
  ], const [
    "🚗 Common parking",
    "🛗 Lift",
  ]),
];


/// Property details, as the admin sends them (highlights, lifestyle, zero brokerage line).
String pitchAdmin(Rec? p, String name, [dynamic src, Rec? b]) {
  final hi = 'Hello${name.isEmpty ? '' : ' $name'},';
  if (p == null) return '$hi\n$_noProp$_sgn';
  final d = _det(p);
  final rentLead = b != null &&
      p['intent'] == 'Both' &&
      _rentWords(b) &&
      !RegExp(r'\b(sale|sell|buy|buying|purchase|resale)\b', caseSensitive: false).hasMatch(s(b['requirement']));
  final sale = !isRent(p) && !rentLead, l = <String>[hi, ''];
  l.add('Thank you for your enquiry${has(src) ? (src == 'Website' ? ' through our website' : ' on $src') : ''}! This is Easy Deals.');
  l.addAll(['', 'Here are the property details:', '']);
  l.add('🏡 ${[p['bhk'], _type(p)].where(has).join(' ')} for ${sale ? 'Sale' : 'Rent'}');
  final loc = [p['project'], p['locality'], p['city']].where(has).join(', ');
  if (loc.isNotEmpty) l.add('📍 $loc');
  if (sale && (numOf(p['price']) ?? 0) != 0) {
    l.add('💰 Price: ${_lakh(p['price'])}');
  } else if ((numOf(p['rent']) ?? 0) != 0) {
    l.add('💰 Rent: ₹${inr(p['rent'])} per month');
  }
  if (has(p['carpet'])) {
    l.add('📐 Carpet Area: ${_plain(p['carpet'])} sq.ft.');
  } else if (has(p['builtup'])) {
    l.add('📐 Super Built-up Area: ${_plain(p['builtup'])} sq.ft.');
  } else if (has(p['sqft'])) {
    l.add('📐 Area: ${_plain(p['sqft'])} sq.ft.');
  }
  if (has(p['floor_no'])) l.add('🏢 Floor: ${p['floor_no']}${has(p['total_floors']) ? ' of ${p['total_floors']}' : ''}');
  if (has(p['furnishing'])) l.add('🛋 Furnishing: ${p['furnishing']}');
  final ex = _extra(p);
  if (ex.isNotEmpty) l.add(ex);
  final pj = _projects.where((x) => x.re.hasMatch(s(p['project']))).firstOrNull;
  final hl = pj != null
      ? pj.hl
      : [
          if (has(p['landmark'])) '📍 Near ${p['landmark']}',
          if (_list(d['amenities']).isNotEmpty) '✨ ${_list(d['amenities']).take(6).join(', ')}',
          if (has(d['usp'])) '⭐ ${d['usp']}',
        ];
  if (hl.isNotEmpty) l.addAll(['', '✨ *Key Highlights*', ...hl]);
  if (pj != null && pj.am.isNotEmpty) l.addAll(['', '🌳 *Lifestyle at the project*', ...pj.am]);
  if (has(p['tour_url'])) l.addAll(['', '🎥 Virtual Tour: ${p['tour_url']}']);
  if (has(d['maps'])) l.addAll(['', '📍 Location: ${d['maps']}']);
  if (sale) l.addAll(['', '💼 *Zero Brokerage* – No Brokerage Charges for Buyers.']);
  l.addAll(['', '📅 Would you like to visit this property? We can arrange a site visit at your convenient time.']);
  l.addAll(['', 'Please share your preferred day and time.', '', 'Regards,', 'Team Easy Deals']);
  return l.join('\n');
}

const buyerTpl = <(String, String)>[
  ('details', 'Property details'),
  ('noans', 'No answer'),
  ('fu', 'Follow-up'),
  ('visit', 'Visit confirmed'),
  ('remind', 'Visit reminder'),
  ('missed', 'Visit missed'),
  ('after', 'After visit'),
  ('price', 'Price discussion'),
  ('last', 'Last follow-up'),
  ('thanks', 'Not interested'),
];
const buyerDcTpl = <(String, String)>[
  ('details', 'Property details'),
  ('noans', 'No answer'),
  ('fu', 'Reminder for YES'),
  ('thanks', 'Closed / not interested'),
];

String buyerDefault(Rec b, Rec? p) {
  final x = has(b['status']) ? s(b['status']) : 'New';
  if (dcLead(b, p)) return x == 'Not Interested' ? 'thanks' : (x != 'New' ? 'fu' : 'details');
  return const {'Follow-up': 'fu', 'Site Visit Scheduled': 'visit', 'Site Visit Done': 'after', 'Not Interested': 'thanks', 'Deal Closed': 'after'}[x] ??
      'details';
}

String _dcBuyer(String k, Rec b, Rec p) {
  final raw = s(b['buyer_name']).trim();
  final bn = raw.isNotEmpty && !RegExp(r'^(buyer|unknown|na|n/a|-)$', caseSensitive: false).hasMatch(raw) ? raw : 'Sir/Madam';
  final d = dt(s(b['lead_date']).split('T').first);
  final on = d == null ? '' : dShort(d).replaceFirst(RegExp('^0'), '');
  if (k == 'fu') {
    final home = '${has(p['bhk']) ? p['bhk'] : has(p['ptype']) ? p['ptype'] : 'property'} at ${has(p['project']) ? p['project'] : s(p['locality'])}';
    return 'Hello $bn,\n\nYour enquiry${on.isEmpty ? '' : ' of $on'} for the $home is still open.\n\nTo connect with the owner, reply YES. Your name and number will be shared with the owner. To close your enquiry, reply NO.\n\nTeam Easy Deals';
  }
  final facts = _list(_det(p)['facts']).where(has).take(3).toList();
  final area = (numOf(p['carpet']) ?? 0) != 0 ? p['carpet'] : p['sqft'];
  return [
    'Hello $bn,',
    '',
    isMatched(b)
        ? 'Thank you for your enquiry with Easy Deals on a property portal. Here is another property, advertised by its owner, that may suit you:'
        : 'Thank you for your enquiry${on.isEmpty ? '' : ' dated $on'}. Here are the details of the property advertised by its owner:',
    '',
    '🏡 ${[has(p['bhk']) ? p['bhk'] : p['ptype'], p['project']].where(has).join(' – ')}',
    if (has(p['locality'])) '📍 Location: ${p['locality']}',
    if ((numOf(p['price']) ?? 0) > 0) '💰 Expected Price: ${_lakh(p['price'])}',
    if ((numOf(area) ?? 0) > 0) '📐 Carpet Area: ${nn(numOf(area)!)} sq. ft.',
    if (has(p['floor_no']) && has(p['total_floors'])) '🏢 Floor: ${p['floor_no']} of ${p['total_floors']}',
    if (has(p['furnishing'])) '🛋 Furnishing: ${p['furnishing']}',
    if (facts.isNotEmpty) ...['', 'Other Details', ...facts.map((x) => '• $x')],
    if (has(p['tour_url'])) ...['', '🎥 Property Tour: ${p['tour_url']}'],
    '',
    'To connect with the owner, reply YES. Your name and mobile number will be shared with the owner so they can contact you about this enquiry.',
    '',
    'Team Easy Deals',
    'Reply STOP to opt out.',
  ].join('\n');
}

/// Message to a buyer. A buyer is only ever messaged about the property they enquired about.
String buyerText(String k, Rec b, Rec? p, {bool admin = false}) {
  final raw = s(b['buyer_name']).trim();
  final fn = raw.isEmpty || raw.toLowerCase() == 'buyer' ? '' : firstWord(raw);
  final hi = 'Hello${fn.isEmpty ? '' : ' $fn'},', w = p == null ? 'the property' : pShort(p);
  if (dcLead(b, p) && (k == 'details' || k == 'fu')) return _dcBuyer(k, b, p!);
  switch (k) {
    case 'missed':
      return '$hi\nWe missed you at the site visit today. No problem, we can reschedule at a time that suits you. Please reply with a convenient day and time.$_sgn';
    case 'price':
      return '$hi\nThank you for your interest in $w. The owner decides the price. If you would like to make an offer, please share it here and we will pass it on to the owner.$_sgn';
    case 'last':
      return '$hi\nWe have not heard back, so we will close your enquiry for $w. If you are still interested in it, just reply here.$_sgn';
    case 'noans':
      return '$hi\nThis is Easy Deals. You recently enquired${has(b['source']) ? ' on ${b['source']}' : ''} about ${p == null ? 'a property' : '*$w*'}. We tried calling you but could not connect.\n\nPlease let us know a convenient time to call, or simply reply "DETAILS" and we will share complete information here.$_sgn';
  }
  if (p == null) return '$hi\n$_noProp$_sgn';
  final v = dt(b['visit_at']), vd = v == null ? '(date)' : dLong(v), vh = v == null ? '(time)' : tm(v, upper: true);
  switch (k) {
    case 'fu':
      final m = _pMedia(p);
      return '$hi\nJust a quick follow-up: *$w* is still available.\n${m.isEmpty ? '' : '\n${m.join('\n')}\n'}\nWould you like to visit the property this week? Weekend visits can also be arranged. Please reply with a convenient day and time.$_sgn';
    case 'visit':
      return '$hi\n✅ *Your site visit is confirmed*\n\n🏡 $w\n📅 $vd, $vh\n${_pLoc(p).join('\n')}\n\nOur team member will meet you at the property. Kindly message us when you are on your way, and let us know in advance if your plans change.$_sgn';
    case 'remind':
      return '$hi\nA friendly reminder of your site visit today at $vh.\n\n🏡 $w\n${_pLoc(p).join('\n')}\n\nPlease reply "YES" to confirm, or let us know if you would like to reschedule.$_sgn';
    case 'after':
      return "$hi\nThank you for visiting ${has(p['project']) ? p['project'] : 'the property'}. We hope you liked it.\n\nPlease share your feedback by replying with a number:\n1️⃣ I liked it, let's discuss further\n2️⃣ I would like to discuss the price\n3️⃣ I want to visit again with family\n4️⃣ I am not interested in this property$_sgn";
    case 'thanks':
      return '$hi\nThank you for letting us know. If you would like to reconsider *$w* later, just reply here and we will be happy to help.$_sgn';
  }
  return admin ? pitchAdmin(p, fn, b['source'], b) : pitchTeam(p, fn);
}

List<String> buyerWarn(String k, Rec b, Rec? p) {
  if (dcLead(b, p)) {
    return [
      dcLive(p!)
          ? 'When the buyer replies YES, tell the admin. Numbers are shared only from the Direct Connect screen.'
          : 'This Direct Connect property is not live now. Do not message buyers yet.'
    ];
  }
  final v = k == 'visit' || k == 'remind';
  return [
    if (k == 'details' && p != null && !has(p['reel_url']) && !has(p['tour_url'])) 'No Reel or virtual tour link is added for this property.',
    if (v && !has(b['visit_at'])) 'Visit date and time is not set. Set it in the lead first.',
    if (v && p != null && !has(_det(p)['maps'])) 'Google Maps link is not added for this property.',
  ];
}

const ownerTpl = <(String, String)>[
  ('first', 'New listing owner'),
  ('after', 'After call'),
  ('nr', 'Not reachable'),
  ('svc', 'Service details'),
  ('fu', 'Follow-up'),
  ('meetc', 'Meeting confirmed'),
  ('meetr', 'Meeting reminder'),
  ('meetd', 'After meeting'),
  ('ni', 'Not interested now'),
  ('welcome', 'Welcome (registered)'),
];

String ownerDefault(Rec l) => switch (s(l['status'])) {
      'new' => 'first',
      'meeting_assigned' => 'meetc',
      'meeting_done' || 'online_meet_done' => 'meetd',
      'not_interested' => 'ni',
      'followup' || 'callback' => 'fu',
      'not_available' || 'ringing' => 'nr',
      _ => 'after',
    };

/// Message to an owner lead.
String ownerText(String k, Rec l, Rec? p) {
  final nm = firstWord(l['name']), hi = 'Hello${nm.isEmpty ? '' : ' $nm'},\n';
  final my = me.name.isEmpty ? 'our team' : firstWord(me.name);
  final fx = pName(l['fe_id']).isEmpty ? 'our executive' : firstWord(pName(l['fe_id']));
  final what = 'your ${[l['bhk'], 'property'].where(has).join(' ')}${has(l['locality']) ? ' in ${l['locality']}' : ''}';
  final mt = fmtT(l['meeting_time']).isEmpty ? '(time)' : fmtT(l['meeting_time']);
  final md = dt(l['meeting_date']);
  final body = switch (k) {
    'first' =>
      'This is $my from Easy Deals, a property marketing platform in Pune. We understand you are planning to sell $what.\n\nWe list your property on 99acres, Magicbricks and Housing.com with photos and a 360 virtual tour. When a buyer confirms interest, we connect the buyer directly with you on WhatsApp, so you speak to buyers yourself.\n\nMay we call you at a convenient time to explain how it works?',
    'after' =>
      'Thank you for speaking with us today about $what.\n\nIn short: we list your property on the major portals and make a virtual tour. Each buyer who asks to connect gets your number, and you get theirs. You then fix the visit and the price directly with the buyer.\n\nPlease let us know a good time for the next step.',
    'nr' =>
      'This is $my from Easy Deals. We tried calling you about $what but could not connect.\n\nPlease tell us a convenient time to call, or reply here if you would like the details on WhatsApp.',
    'svc' =>
      'Here is how Easy Deals Direct Connect works for $what:\n\n1. Professional listing on 99acres, Magicbricks and Housing.com\n2. Photos and a 360 virtual tour of your property\n3. We share the property details with each buyer who enquires\n4. When a buyer asks to connect, we share your number with them and theirs with you\n5. You speak to the buyer directly and plan the visit\n\nYour number is shared only with buyers who ask for it. We will explain the plan and fees on a call. When can we speak?',
    'fu' =>
      'Just checking in on $what. Have you had a chance to think about listing it with us?\n\nWe are happy to answer any questions. Please reply with a time that suits you.',
    'meetc' =>
      'Your meeting with our executive $fx is confirmed.\n\nDate: ${md == null ? '(date)' : dLong(md)}\nTime: $mt\nPlace: $what\n\nPlease keep ready: ownership proof, society details and your expected price. Let us know if your plans change.',
    'meetr' => 'A friendly reminder: our executive $fx will meet you today at $mt for $what. Please reply YES to confirm.',
    'meetd' =>
      'Thank you for your time today. Once the registration is complete, we will take photos and a video of your property and start the listing.\n\nPlease share any pending details or documents. Feel free to message us for any questions.',
    'ni' => 'Thank you for letting us know. If you would like to list your property with us later, please message us anytime.',
    _ =>
      'Welcome to Easy Deals. ${what[0].toUpperCase()}${what.substring(1)} is now registered with us.\n\nNext steps: we will take photos and a video and create your listing. ${p != null && !isDC(p) ? 'We will keep you updated on every enquiry and visit.' : 'When a buyer asks to connect, we will share your number with them and send you their name and number.'}',
  };
  return '$hi$body$_sgn';
}

List<(String, String)> dealTpl(Rec? p) => [
      ('nol', 'No leads yet'),
      ('enq', 'Enquiries received'),
      if (!isDC(p)) ...[('vis', 'Visit scheduled'), ('arr', 'Visit arrangement'), ('fb', 'Visit feedback'), ('offer', 'Buyer offer')],
      ('wk', isDC(p) ? 'Enquiry update' : 'Weekly update'),
      ('price', 'Price advice'),
      ('refresh', 'Listing refresh'),
    ];

List<String> livePortals(Rec? p) => [
      for (final x in s(p?['portal_status']).split('|'))
        if (x.contains(':') && x.split(':')[1].trim().toLowerCase().startsWith('live')) x.split(':')[0].trim()
    ];

/// Message to an owner whose property is with us. [n] = buyer enquiries so far.
String dealText(String k, Rec l, Rec? p, int n) {
  final live = livePortals(p);
  final pt = live.isEmpty
      ? 'your selected property portals'
      : live.length == 1
          ? live.first
          : '${live.sublist(0, live.length - 1).join(', ')} and ${live.last}';
  final nm = firstWord(has(p?['owner_name']) ? p!['owner_name'] : l['name']);
  final pr = '${has(p?['project']) ? p!['project'] : has(l['property']) ? l['property'] : 'your property'}${p == null ? '' : ' (${p['id']})'}';
  final dc = isDC(p);
  final body = switch (k) {
    'nol' =>
      'Here is a status update on your property, $pr. Your property is live on $pt.\n\nNo buyer enquiry has come in yet. We are monitoring the listing closely, and the overall market is moving slowly at the moment. We will inform you as soon as a genuine enquiry arrives.',
    'enq' =>
      'Good news. We have received $n buyer enquir${n == 1 ? 'y' : 'ies'} for your property, $pr.\n\n${dc ? 'We share the property details with each buyer and ask if they want to connect with you. When a buyer says yes, you get their name and number.' : 'Our team is following up with each buyer and will share the visit schedule with you.'}',
    'vis' =>
      'A buyer has shown interest in your property, $pr, and a visit is planned on [date] at [time].\n\nPlease let us know if this time works for you.',
    'arr' =>
      'Buyers are interested in your property, $pr, and we would like to plan site visits smoothly. Could you please tell us which days and timings suit you for visits, and who will be available to open the flat or where the key can be collected?',
    'fb' => 'A buyer visited your property, $pr, on [date]. Feedback: [feedback]\n\nWe will keep following up with the buyer and update you.',
    'offer' =>
      'A buyer who visited your property, $pr, has shared an offer of [amount]. The price is your decision. Please share your reply and we will pass it on to the buyer.',
    'price' =>
      'Your property, $pr, has had $n enquiries so far. A change in the listed price can bring more enquiries on your listing.\n\nThe price is your decision. Would you like to update it?',
    'refresh' =>
      'Your listing for $pr has been live for some time. We are refreshing it on the portals so it stays visible to buyers. Please confirm that the property is still available at the same price.',
    _ =>
      '${dc ? 'Enquiry' : 'Weekly'} update for $pr:\n- Live on: $pt\n- Total enquiries so far: $n${dc ? '' : '\n- Site visits: [number]'}\n\nWe will keep you posted on any progress.',
  };
  return 'Namaste ${nm.isEmpty ? 'Sir/Madam' : '$nm ji'},\n\n$body\n\nWarm regards,\nTeam Easy Deals';
}
