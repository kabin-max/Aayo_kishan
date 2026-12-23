-- The vegetable picture grid. Safe to run again; ids must never change meaning.
insert into public.produce_types (id, name_ne, name_en, category) values
  (1,  'गोलभेंडा',      'Tomato',          'fruiting'),
  (2,  'आलु',          'Potato',          'root'),
  (3,  'प्याज',         'Onion',           'root'),
  (4,  'काउली',        'Cauliflower',     'other'),
  (5,  'बन्दा',         'Cabbage',         'leafy'),
  (6,  'रायोको साग',    'Mustard greens',  'leafy'),
  (7,  'पालुङ्गो',       'Spinach',         'leafy'),
  (8,  'मुला',          'Radish',          'root'),
  (9,  'गाजर',         'Carrot',          'root'),
  (10, 'काँक्रो',        'Cucumber',        'fruiting'),
  (11, 'भन्टा',         'Eggplant',        'fruiting'),
  (12, 'भिन्डी',        'Okra',            'fruiting'),
  (13, 'करेला',        'Bitter gourd',    'fruiting'),
  (14, 'लौका',         'Bottle gourd',    'fruiting'),
  (15, 'घिरौंला',       'Sponge gourd',    'fruiting'),
  (16, 'फर्सी',         'Pumpkin',         'fruiting'),
  (17, 'खुर्सानी',       'Chilli',          'fruiting'),
  (18, 'भेडे खुर्सानी',   'Capsicum',        'fruiting'),
  (19, 'सिमी',         'Green beans',     'fruiting'),
  (20, 'केराउ',        'Green peas',      'fruiting'),
  (21, 'लसुन',         'Garlic',          'root'),
  (22, 'अदुवा',        'Ginger',          'root'),
  (23, 'धनियाँ',       'Coriander',       'leafy'),
  (24, 'च्याउ',         'Mushroom',        'other')
on conflict (id) do update
set name_ne = excluded.name_ne, name_en = excluded.name_en, category = excluded.category;
