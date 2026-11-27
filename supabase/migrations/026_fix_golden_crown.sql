-- 026 — Fix golden_crown badge condition
-- السبب: كان بيستخدم weekly_jamaah_count مع target 30 (غير منطقي)
-- الحل: monthly_jamaah_count (30 صلاة جماعة/مسجد خلال 30 يوم)

UPDATE public.badges
SET condition = 'monthly_jamaah_count'
WHERE id = 'golden_crown'
  AND condition = 'weekly_jamaah_count';

-- تأكيد
SELECT id, name_ar, condition, target_value
FROM public.badges
WHERE id IN (
  'first_launch', 'fajr_knight', 'jamaah_regular',
  'mosque_builders', 'arihna_knight', 'golden_crown'
)
ORDER BY id;