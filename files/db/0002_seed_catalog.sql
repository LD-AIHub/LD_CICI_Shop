-- 自动生成，请勿手工修改。重新生成：node files/db/seed/generate-seed.mjs

begin;

insert into brands (slug, code, name_en, name_zh, tagline, country, founded, sort_order) values
  ('chanel', 'CH', 'CHANEL', '香奈儿', '经典巴黎优雅', 'FR', 1910, 1),
  ('dior', 'DI', 'DIOR', '迪奥', '法式奢华艺术', 'FR', 1946, 2),
  ('ysl', 'YS', 'YSL', '圣罗兰', '大胆前卫之美', 'FR', 1961, 3),
  ('estee-lauder', 'EL', 'ESTÉE LAUDER', '雅诗兰黛', '科研护肤权威', 'US', 1946, 4),
  ('lancome', 'LA', 'LANCÔME', '兰蔻', '法式幸福美学', 'FR', 1935, 5),
  ('guerlain', 'GU', 'GUERLAIN', '娇兰', '香水世家传承', 'FR', 1828, 6),
  ('sk-ii', 'SK', 'SK-II', 'SK-II', 'Pitera 奇迹之泉', 'JP', 1980, 7),
  ('clinique', 'CL', 'CLINIQUE', '倩碧', '皮肤科医生研发', 'US', 1968, 8),
  ('shiseido', 'SH', 'SHISEIDO', '资生堂', '日式精准之美', 'JP', 1872, 9),
  ('clarins', 'CR', 'CLARINS', '娇韵诗', '植物精粹护肤', 'FR', 1954, 10)
on conflict (slug) do update set code = excluded.code, name_en = excluded.name_en, name_zh = excluded.name_zh, tagline = excluded.tagline, country = excluded.country, founded = excluded.founded, sort_order = excluded.sort_order;

insert into categories (slug, name_en, name_zh, level, parent_id, sort_order) values
  ('skincare', 'Skincare', '护肤', 0, null, 1),
  ('makeup', 'Makeup', '彩妆', 0, null, 2),
  ('fragrance', 'Fragrance', '香水', 0, null, 3)
on conflict (slug) do update set name_en = excluded.name_en, name_zh = excluded.name_zh, sort_order = excluded.sort_order;

insert into categories (slug, name_en, name_zh, level, parent_id, sort_order) values
  ('cleanser', 'Cleanser', '洁面', 1, (select id from categories where slug = 'skincare'), 1),
  ('toner', 'Toner', '爽肤水', 1, (select id from categories where slug = 'skincare'), 2),
  ('serum', 'Serum', '精华液', 1, (select id from categories where slug = 'skincare'), 3),
  ('cream', 'Moisturizer', '面霜', 1, (select id from categories where slug = 'skincare'), 4),
  ('mask', 'Mask', '面膜', 1, (select id from categories where slug = 'skincare'), 5),
  ('eye-cream', 'Eye Cream', '眼霜', 1, (select id from categories where slug = 'skincare'), 6),
  ('sunscreen', 'Sunscreen', '防晒', 1, (select id from categories where slug = 'skincare'), 7),
  ('lipstick', 'Lipstick', '口红', 1, (select id from categories where slug = 'makeup'), 1),
  ('foundation', 'Foundation', '粉底液', 1, (select id from categories where slug = 'makeup'), 2),
  ('powder', 'Powder', '粉饼', 1, (select id from categories where slug = 'makeup'), 3),
  ('eyeshadow', 'Eyeshadow', '眼影', 1, (select id from categories where slug = 'makeup'), 4),
  ('blush', 'Blush', '腮红', 1, (select id from categories where slug = 'makeup'), 5),
  ('mascara', 'Mascara', '睫毛膏', 1, (select id from categories where slug = 'makeup'), 6),
  ('eyeliner', 'Eyeliner', '眼线', 1, (select id from categories where slug = 'makeup'), 7),
  ('women-edp', 'Eau de Parfum', '女士香水', 1, (select id from categories where slug = 'fragrance'), 1),
  ('edt', 'Eau de Toilette', '淡香水', 1, (select id from categories where slug = 'fragrance'), 2),
  ('gift-set', 'Gift Set', '香水套装', 1, (select id from categories where slug = 'fragrance'), 3),
  ('home-fragrance', 'Home Fragrance', '香氛产品', 1, (select id from categories where slug = 'fragrance'), 4)
on conflict (slug) do update set name_en = excluded.name_en, name_zh = excluded.name_zh, parent_id = excluded.parent_id, sort_order = excluded.sort_order;

commit;
