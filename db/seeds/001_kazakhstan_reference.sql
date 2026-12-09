-- Reference hubs & border checkpoints for Kazakhstan & international corridors
INSERT INTO hubs (name_ru, country, kind, location) VALUES
  ('Алматы', 'KZ', 'city', ST_SetSRID(ST_MakePoint(76.8897, 43.2389), 4326)::geography),
  ('Астана', 'KZ', 'city', ST_SetSRID(ST_MakePoint(71.4491, 51.1694), 4326)::geography),
  ('Шымкент', 'KZ', 'city', ST_SetSRID(ST_MakePoint(69.5901, 42.3417), 4326)::geography),
  ('Караганда', 'KZ', 'city', ST_SetSRID(ST_MakePoint(73.1094, 49.8047), 4326)::geography),
  ('Актау', 'KZ', 'city', ST_SetSRID(ST_MakePoint(51.1601, 43.6532), 4326)::geography),
  ('Актобе', 'KZ', 'city', ST_SetSRID(ST_MakePoint(57.1670, 50.2839), 4326)::geography),
  ('Новосибирск', 'RU', 'city', ST_SetSRID(ST_MakePoint(82.9346, 55.0084), 4326)::geography),
  ('Москва', 'RU', 'city', ST_SetSRID(ST_MakePoint(37.6173, 55.7558), 4326)::geography),
  ('Екатеринбург', 'RU', 'city', ST_SetSRID(ST_MakePoint(60.5975, 56.8389), 4326)::geography),
  ('Урумчи', 'CN', 'city', ST_SetSRID(ST_MakePoint(87.6168, 43.8256), 4326)::geography),
  ('Ташкент', 'UZ', 'city', ST_SetSRID(ST_MakePoint(69.2401, 41.2995), 4326)::geography),
  ('Бишкек', 'KG', 'city', ST_SetSRID(ST_MakePoint(74.5698, 42.8746), 4326)::geography),
  ('ПП «Нур Жолы» — Хоргос', 'KZ', 'checkpoint', ST_SetSRID(ST_MakePoint(80.3881, 44.1422), 4326)::geography),
  ('ПП «Достык» — Алашанькоу', 'KZ', 'checkpoint', ST_SetSRID(ST_MakePoint(82.4820, 45.2528), 4326)::geography),
  ('ПП «Бахты» — Покиту', 'KZ', 'checkpoint', ST_SetSRID(ST_MakePoint(82.7196, 46.6632), 4326)::geography),
  ('ПП «Майкапчагай» — Зимунай', 'KZ', 'checkpoint', ST_SetSRID(ST_MakePoint(85.6226, 47.4981), 4326)::geography),
  ('ПП «Жибек Жолы»', 'KZ', 'checkpoint', ST_SetSRID(ST_MakePoint(69.3600, 41.4660), 4326)::geography),
  ('ПП «Жайсан»', 'KZ', 'checkpoint', ST_SetSRID(ST_MakePoint(55.7740, 50.8380), 4326)::geography)
ON CONFLICT DO NOTHING;
