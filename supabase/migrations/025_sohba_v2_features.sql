-- ============================================================
-- 025 — Sohba v2 features
-- 1. mosque status (50 hasanat)
-- 2. groups leaderboard by duration
-- 3. multi-group challenges + winner announcement
-- 4. 6 new badges
-- ============================================================

-- ============================================================
-- 1. mosque status
-- ============================================================
DO $$
BEGIN
  ALTER TABLE public.prayer_logs DROP CONSTRAINT IF EXISTS prayer_logs_status_check;
  ALTER TABLE public.prayer_logs
    ADD CONSTRAINT prayer_logs_status_check
    CHECK (status IN ('upcoming', 'pending', 'mosque', 'congregation', 'individual', 'missed'));
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

-- تحديث أي صف قديم بـ status = mosque (احتياطًا)
UPDATE public.prayer_logs
SET hasanat = 50
WHERE status = 'mosque' AND hasanat <> 50;

-- ============================================================
-- 2. groups leaderboard
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_groups_leaderboard(
  p_start_date date,
  p_end_date   date
)
RETURNS TABLE (
  group_id      uuid,
  group_name    text,
  members_count bigint,
  mosque_count  bigint,
  total_points  bigint,
  avg_points    numeric,
  rank          bigint
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  WITH group_scores AS (
    SELECT
      g.id AS group_id,
      g.name AS group_name,
      COUNT(DISTINCT gm.user_id) AS members_count,
      COUNT(pl.id) FILTER (WHERE pl.status = 'mosque') AS mosque_count,
      COALESCE(SUM(pl.hasanat), 0) AS total_points
    FROM public.groups g
    LEFT JOIN public.group_members gm ON gm.group_id = g.id
    LEFT JOIN public.prayer_logs pl
      ON pl.user_id = gm.user_id
      AND pl.date BETWEEN p_start_date AND p_end_date
    GROUP BY g.id, g.name
  )
  SELECT
    group_id,
    group_name,
    members_count,
    mosque_count,
    total_points,
    ROUND(total_points::numeric / GREATEST(members_count, 1), 1) AS avg_points,
    DENSE_RANK() OVER (ORDER BY total_points DESC) AS rank
  FROM group_scores
  ORDER BY total_points DESC;
$$;

GRANT EXECUTE ON FUNCTION public.get_groups_leaderboard(date, date) TO authenticated;

-- ============================================================
-- 3. multi-group challenges
-- ============================================================
ALTER TABLE public.challenges
  ADD COLUMN IF NOT EXISTS daily_time      text DEFAULT '00:00',
  ADD COLUMN IF NOT EXISTS status          text DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS winner_group_id uuid REFERENCES public.groups(id),
  ADD COLUMN IF NOT EXISTS winner_name     text;

CREATE TABLE IF NOT EXISTS public.challenge_groups (
  challenge_id uuid REFERENCES public.challenges(id) ON DELETE CASCADE,
  group_id     uuid REFERENCES public.groups(id) ON DELETE CASCADE,
  PRIMARY KEY (challenge_id, group_id)
);

ALTER TABLE public.challenge_groups ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "read all challenge_groups" ON public.challenge_groups;
CREATE POLICY "read all challenge_groups" ON public.challenge_groups
  FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "admin write challenge_groups" ON public.challenge_groups;
CREATE POLICY "admin write challenge_groups" ON public.challenge_groups
  FOR ALL USING (false);

-- ------------------------------------------------------------
-- create_multi_group_challenge
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_multi_group_challenge(
  p_title       text,
  p_type        text,
  p_daily_time  text,
  p_target_days int,
  p_group_ids   uuid[]
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_challenge_id uuid;
  v_gid uuid;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND is_admin = true
  ) THEN
    RAISE EXCEPTION 'admin only';
  END IF;

  INSERT INTO public.challenges
    (group_id, title, type, target_days, daily_time, starts_at, ends_at, status)
  VALUES (
    p_group_ids[1],
    p_title,
    p_type,
    p_target_days,
    p_daily_time,
    now(),
    now() + make_interval(days => p_target_days),
    'active'
  )
  RETURNING id INTO v_challenge_id;

  FOREACH v_gid IN ARRAY p_group_ids LOOP
    INSERT INTO public.challenge_groups (challenge_id, group_id)
    VALUES (v_challenge_id, v_gid)
    ON CONFLICT DO NOTHING;
  END LOOP;

  RETURN v_challenge_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_multi_group_challenge(text, text, text, int, uuid[]) TO authenticated;

-- ------------------------------------------------------------
-- finalize_challenge_and_notify
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.finalize_challenge_and_notify(p_challenge_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_challenge    record;
  v_winner_id    uuid;
  v_winner_name  text;
  v_winner_score bigint;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND is_admin = true
  ) THEN
    RAISE EXCEPTION 'admin only';
  END IF;

  SELECT * INTO v_challenge FROM public.challenges WHERE id = p_challenge_id;

  SELECT g.id, g.name, COALESCE(SUM(pl.hasanat), 0) AS pts
  INTO v_winner_id, v_winner_name, v_winner_score
  FROM public.challenge_groups cg
  JOIN public.groups g ON g.id = cg.group_id
  JOIN public.group_members gm ON gm.group_id = g.id
  LEFT JOIN public.prayer_logs pl
    ON pl.user_id = gm.user_id
    AND pl.date BETWEEN v_challenge.starts_at::date AND v_challenge.ends_at::date
  WHERE cg.challenge_id = p_challenge_id
  GROUP BY g.id, g.name
  ORDER BY pts DESC
  LIMIT 1;

  UPDATE public.challenges
  SET status = 'finished',
      winner_group_id = v_winner_id,
      winner_name = v_winner_name
  WHERE id = p_challenge_id;

  INSERT INTO public.notifications (user_id, type, title, message, icon)
  SELECT DISTINCT
    gm.user_id,
    'challenge_winner',
    'انتهى تحدي: ' || v_challenge.title,
    'الفائز: فرقة "' || COALESCE(v_winner_name, 'غير محدد') || '" بمجموع ' ||
      COALESCE(v_winner_score, 0) || ' حسنة! مبارك للأبطال.',
    'trophy'
  FROM public.challenge_groups cg
  JOIN public.group_members gm ON gm.group_id = cg.group_id
  WHERE cg.challenge_id = p_challenge_id;

  RETURN COALESCE(v_winner_name, 'لا يوجد مشاركون');
END;
$$;

GRANT EXECUTE ON FUNCTION public.finalize_challenge_and_notify(uuid) TO authenticated;

-- ============================================================
-- 4. 6 new badges
-- ============================================================
INSERT INTO public.badges
  (id, name_ar, description, icon, tier, category, condition, target_value, reward_hasanat, is_secret)
VALUES
  ('first_launch',    'بداية الانطلاق',   'تسجيل أول صلاة في الأسبوع',        'star',        'platinum', 'prayer', 'weekly_prayers_count', 1,   50,  false),
  ('fajr_knight',     'فارس الفجر',       'صلاة الفجر في المسجد 3 أيام',      'wb_twilight', 'bronze',   'prayer', 'fajr_mosque_days',     3,   100, false),
  ('jamaah_regular',  'مواظب الجماعة',    'إتمام 15 صلاة جماعة في الأسبوع',   'groups',      'silver',   'prayer', 'weekly_jamaah_count',  15,  150, false),
  ('mosque_builders', 'عمّار المساجد',    'أداء 20 صلاة في المسجد',           'mosque',      'silver',   'prayer', 'weekly_mosque_count',  20,  200, false),
  ('arihna_knight',   'فارس أرحنا بها',   'الوصول إلى 850 حسنة فأكثر',        'nightlight',  'gold',     'special','weekly_hasanat',       850, 250, false),
  ('golden_crown',    'التاج الذهبي',     'إتمام 30 صلاة جماعة كاملة',        'crown',       'gold',     'streak', 'weekly_jamaah_count',  30,  500, false)
ON CONFLICT (id) DO UPDATE SET
  name_ar      = EXCLUDED.name_ar,
  description  = EXCLUDED.description,
  icon         = EXCLUDED.icon,
  tier         = EXCLUDED.tier,
  target_value = EXCLUDED.target_value;