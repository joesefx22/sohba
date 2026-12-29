-- ============================================================
-- SOHBA — Migration 027
-- Unified Mission-Based Badges Catalog + Server Badge Context RPC
-- ============================================================
-- Fully idempotent (safe to re-run):
--   1. Ensures authentic Quran / Hadith `sources` exist.
--   2. Normalizes and upserts the unified `badges` catalog with
--      concrete, measurable Arabic missions, exact conditions,
--      targets/compound requirements, rewards, and source links.
--   3. Upgrades `unlock_badge` to idempotently award `reward_hasanat`
--      via `award_hasanat` on first unlock.
--   4. Adds `get_user_badge_context(p_user_id uuid)` SECURITY DEFINER
--      RPC returning all live counters & recent daily facts in one
--      fast round-trip.
-- ============================================================

-- ============================================================
-- 1. AUTHENTIC SOURCES (Quran & Sahih Hadith references)
-- ============================================================
insert into public.sources (id, text_ar, reference, grade)
values
  ('fajr_bushra',      'بَشِّرِ المَشَّائِينَ فِي الظُّلَمِ إِلَى المَسَاجِدِ بِالنُّورِ التَّامِّ يَوْمَ القِيَامَةِ', 'سنن الترمذي 223 — صححه الألباني', 'صحيح'),
  ('salah_wasat',      'حَافِظُوا عَلَى الصَّلَوَاتِ وَالصَّلَاةِ الْوُسْطَى', 'سورة البقرة: 238', 'قرآن'),
  ('salah_malaika',    'يَتَعَاقَبُونَ فِيكُمْ مَلَائِكَةٌ بِاللَّيْلِ وَمَلَائِكَةٌ بِالنَّهَارِ', 'صحيح البخاري 555', 'صحيح'),
  ('qiyam_best',       'أَفْضَلُ الصَّلَاةِ بَعْدَ الْفَرِيضَةِ صَلَاةُ اللَّيْلِ', 'صحيح مسلم 1163', 'صحيح'),
  ('sunan_12',         'مَنْ صَلَّى اثْنَتَيْ عَشْرَةَ رَكْعَةً فِي يَوْمٍ وَلَيْلَةٍ بُنِيَ لَهُ بِهِنَّ بَيْتٌ فِي الْجَنَّةِ', 'صحيح مسلم 728', 'صحيح'),
  ('fajr_shahid',      'مَنْ صَلَّى الصُّبْحَ فَهُوَ فِي ذِمَّةِ اللَّهِ', 'صحيح مسلم 657', 'صحيح'),
  ('jamaah_27',        'صَلَاةُ الجَمَاعَةِ تَفْضُلُ صَلَاةَ الفَذِّ بِسَبْعٍ وَعِشْرِينَ دَرَجَةً', 'صحيح البخاري 645 وصحيح مسلم 650', 'متفق عليه'),
  ('mosque_steps',     'مَنْ غَدَا إِلَى الْمَسْجِدِ أَوْ رَاحَ أَعَدَّ اللَّهُ لَهُ فِي الْجَنَّةِ نُزُلًا كُلَّمَا غَدَا أَوْ رَاحَ', 'صحيح البخاري 662 وصحيح مسلم 669', 'متفق عليه'),
  ('qiyam_isha_fajr',  'مَنْ صَلَّى الْعِشَاءَ فِي جَمَاعَةٍ فَكَأَنَّمَا قَامَ نِصْفَ اللَّيْلِ، وَمَنْ صَلَّى الصُّبْحَ فِي جَمَاعَةٍ فَكَأَنَّمَا صَلَّى اللَّيْلَ كُلَّهُ', 'صحيح مسلم 656', 'صحيح'),
  ('duha_sadaqah',     'يُصْبِحُ عَلَى كُلِّ سُلَامَى مِنْ أَحَدِكُمْ صَدَقَةٌ، وَيُجْزِئُ مِنْ ذَلِكَ رَكْعَتَانِ يَرْكَعُهُمَا مِنَ الضُّحَى', 'صحيح مسلم 720', 'صحيح'),
  ('deeds_consistent', 'أَحَبُّ الأَعْمَالِ إِلَى اللَّهِ أَدْوَمُهَا وَإِنْ قَلَّ', 'صحيح البخاري 6464 وصحيح مسلم 783', 'متفق عليه'),
  ('athkar_living',    'مَثَلُ الَّذِي يَذْكُرُ رَبَّهُ وَالَّذِي لَا يَذْكُرُ رَبَّهُ مَثَلُ الْحَيِّ وَالْمَيِّتِ', 'صحيح البخاري 6407', 'صحيح'),
  ('hasanat_multiply', 'مَنْ جَاءَ بِالْحَسَنَةِ فَلَهُ عَشْرُ أَمْثَالِهَا', 'سورة الأنعام: 160', 'قرآن'),
  ('arihna_bina',      'يَا بِلَالُ أَقِمِ الصَّلَاةَ، أَرِحْنَا بِهَا', 'سنن أبي داود 4985 — صححه الألباني', 'صحيح')
on conflict (id) do update set
  text_ar   = excluded.text_ar,
  reference = excluded.reference,
  grade     = excluded.grade;

-- ============================================================
-- 2. UNIFIED MISSION-BASED BADGE CATALOG
-- ============================================================
-- Preserves all existing badge IDs referenced by user_badges & titles,
-- preserves category CHECK ('prayer','streak','athkar','special'),
-- and preserves tier CHECK ('bronze','silver','gold','platinum').
alter table public.badges
  add column if not exists requirements jsonb,
  add column if not exists source_id text references public.sources(id);

insert into public.badges (
  id, name_ar, description, icon, tier, category,
  condition, target_value, requirements,
  reward_xp, reward_hasanat, is_secret, source_id
)
values
  -- ── Prayer (الصلاة) ──────────────────────────────────────
  (
    'first_launch',
    'بداية الانطلاق',
    'سجّل أول صلاة مكتوبة لك خلال هذا الأسبوع',
    'star', 'bronze', 'prayer',
    'weekly_prayers_count', 1, null,
    50, 50, false, 'salah_wasat'
  ),
  (
    'fajr_knight',
    'فارس الفجر',
    'صلِّ الفجر في المسجد 3 أيام خلال أسبوع',
    'wb_twilight', 'bronze', 'prayer',
    'fajr_mosque_days', 3, null,
    100, 100, false, 'fajr_shahid'
  ),
  (
    'fajr_mosque_7',
    'مشّاء الظُّلم',
    'صلِّ الفجر في المسجد 7 أيام خلال أسبوع',
    'wb_twilight', 'gold', 'prayer',
    'fajr_mosque_days', 7, null,
    300, 250, false, 'fajr_bushra'
  ),
  (
    'fajr_7',
    'نور الفجر',
    'صلِّ الفجر جماعة أو في المسجد 7 أيام متتالية',
    'wb_twilight', 'bronze', 'prayer',
    'fajr_congregation_streak', 7, null,
    100, 100, false, 'fajr_bushra'
  ),
  (
    'fajr_30',
    'بشير المشّائين',
    'صلِّ الفجر جماعة أو في المسجد 30 يومًا متتاليًا',
    'wb_twilight', 'silver', 'prayer',
    'fajr_congregation_streak', 30, null,
    300, 250, false, 'fajr_bushra'
  ),
  (
    'fajr_100',
    'نور تام',
    'صلِّ الفجر جماعة أو في المسجد 100 يوم متتالي',
    'wb_twilight', 'platinum', 'prayer',
    'fajr_congregation_streak', 100, null,
    700, 500, false, 'fajr_bushra'
  ),
  (
    'jamaah_regular',
    'مواظب الجماعة',
    'أتمّ 15 صلاة جماعة أو مسجد خلال أسبوع واحد',
    'groups', 'silver', 'prayer',
    'weekly_jamaah_count', 15, null,
    150, 150, false, 'jamaah_27'
  ),
  (
    'mosque_builders',
    'عمّار المساجد',
    'صلِّ 20 صلاة في المسجد خلال أسبوع واحد',
    'mosque', 'silver', 'prayer',
    'weekly_mosque_count', 20, null,
    200, 200, false, 'mosque_steps'
  ),
  (
    'weekly_full_35',
    'أسبوع الكمال',
    'أتمّ 35 صلاة مكتوبة خلال أسبوع واحد',
    'trophy', 'gold', 'prayer',
    'weekly_prayers_count', 35, null,
    350, 300, false, 'salah_wasat'
  ),
  (
    'prayer_30',
    'الصلوات الخمس',
    'أتمّ الصلوات الخمس في وقتها 30 يومًا متتاليًا',
    'mosque', 'gold', 'prayer',
    'all_prayers_on_time', 30, null,
    400, 350, false, 'salah_malaika'
  ),

  -- ── Streak (المواصلة) ────────────────────────────────────
  (
    'streak_7',
    'بداية الطريق',
    'حافظ على سلسلة مواصلة 7 أيام متتالية',
    'local_fire_department', 'bronze', 'streak',
    'overall_streak', 7, null,
    75, 75, false, 'deeds_consistent'
  ),
  (
    'streak_30',
    'الثبات',
    'حافظ على سلسلة مواصلة 30 يومًا متتاليًا',
    'local_fire_department', 'silver', 'streak',
    'overall_streak', 30, null,
    250, 200, false, 'deeds_consistent'
  ),
  (
    'golden_crown',
    'التاج الذهبي',
    'أتمّ 30 صلاة جماعة أو مسجد خلال 30 يومًا',
    'crown', 'gold', 'streak',
    'monthly_jamaah_count', 30, null,
    350, 300, false, 'jamaah_27'
  ),
  (
    'streak_100',
    'الاستقامة',
    'حافظ على سلسلة مواصلة 100 يوم متتالي',
    'crown', 'gold', 'streak',
    'overall_streak', 100, null,
    800, 400, false, 'deeds_consistent'
  ),
  (
    'streak_365',
    'السابقون',
    'حافظ على سلسلة مواصلة 365 يومًا متتاليًا',
    'workspace_premium', 'platinum', 'streak',
    'overall_streak', 365, null,
    2000, 800, false, 'deeds_consistent'
  ),

  -- ── Qiyam, Sunnah & Athkar (القيام والأذكار — category='athkar') ──
  (
    'night_prayer',
    'صلاة في جوف الليل',
    'أدِّ صلاتي الشفع والوتر في ليلة واحدة',
    'nightlight', 'bronze', 'athkar',
    'compound', 2, '{"all_of":["shaf","witr"]}'::jsonb,
    120, 90, false, 'qiyam_best'
  ),
  (
    'duha_house',
    'صدقة عن كل عضو',
    'صلِّ ركعتي الضحى في يومك',
    'wb_sunny', 'bronze', 'athkar',
    'compound', 1, '{"has_duha":true}'::jsonb,
    100, 80, false, 'duha_sadaqah'
  ),
  (
    'sunan_12_house',
    'بيت في الجنة',
    'صلِّ 12 ركعة من السنن الرواتب في يوم واحد',
    'mosque', 'gold', 'athkar',
    'compound', 12, '{"min_sunnah_rakat":12}'::jsonb,
    350, 150, false, 'sunan_12'
  ),
  (
    'qiyam_7',
    'قيام الليل',
    'صلِّ قيام الليل 7 ليالٍ متتالية',
    'nightlight', 'silver', 'athkar',
    'qiyam_streak', 7, null,
    180, 150, false, 'qiyam_best'
  ),
  (
    'qiyam_30',
    'قوّام الليل',
    'صلِّ قيام الليل 30 ليلة متتالية',
    'nightlight', 'gold', 'athkar',
    'qiyam_streak', 30, null,
    450, 350, false, 'qiyam_best'
  ),
  (
    'qiyam_full_night',
    'قوّام الليل كله',
    'اجمع في ليلة واحدة بين العشاء والفجر جماعة مع الشفع والوتر',
    'sparkle', 'platinum', 'athkar',
    'compound', 4, '{"all_of":["isha_congregation","fajr_congregation","shaf","witr"]}'::jsonb,
    500, 250, false, 'qiyam_isha_fajr'
  ),
  (
    'athkar_7',
    'حافظ الأذكار',
    'داوم على أذكار اليوم 7 أيام متتالية',
    'book', 'bronze', 'athkar',
    'athkar_streak', 7, null,
    80, 80, false, 'athkar_living'
  ),
  (
    'athkar_30',
    'ذاكر الله',
    'داوم على أذكار اليوم 30 يومًا متتاليًا',
    'book', 'silver', 'athkar',
    'athkar_streak', 30, null,
    250, 200, false, 'athkar_living'
  ),

  -- ── Special (خاصة) ───────────────────────────────────────
  (
    'arihna_knight',
    'فارس أرحنا بها',
    'اجمع 850 حسنة خلال أسبوع واحد',
    'sparkle', 'gold', 'special',
    'weekly_hasanat', 850, null,
    300, 250, false, 'arihna_bina'
  ),
  (
    'hasanat_1000',
    'غارس الحسنات',
    'اجمع 1000 حسنة في رصيدك الإجمالي',
    'star', 'silver', 'special',
    'total_hasanat', 1000, null,
    200, 150, false, 'hasanat_multiply'
  ),
  (
    'hasanat_5000',
    'سابق بالخيرات',
    'اجمع 5000 حسنة في رصيدك الإجمالي',
    'workspace_premium', 'platinum', 'special',
    'total_hasanat', 5000, null,
    600, 400, false, 'hasanat_multiply'
  )
on conflict (id) do update set
  name_ar        = excluded.name_ar,
  description    = excluded.description,
  icon           = excluded.icon,
  tier           = excluded.tier,
  category       = excluded.category,
  condition      = excluded.condition,
  target_value   = excluded.target_value,
  requirements   = excluded.requirements,
  reward_xp      = excluded.reward_xp,
  reward_hasanat = excluded.reward_hasanat,
  is_secret      = excluded.is_secret,
  source_id      = excluded.source_id;

-- ============================================================
-- 3. UPGRADE unlock_badge: idempotent reward_hasanat grant
-- ============================================================
create or replace function public.unlock_badge(
  p_user_id uuid,
  p_badge_id text
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_reward_hasanat int := 0;
  v_inserted int := 0;
begin
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  select coalesce(reward_hasanat, 0)
  into v_reward_hasanat
  from public.badges
  where id = p_badge_id;

  if not found then
    raise exception 'Badge not found: %', p_badge_id;
  end if;

  insert into public.user_badges (user_id, badge_id, unlocked_at)
  values (p_user_id, p_badge_id, now())
  on conflict (user_id, badge_id) do nothing;

  get diagnostics v_inserted = row_count;

  if v_inserted > 0 and v_reward_hasanat > 0 and v_reward_hasanat <= 1000 then
    perform public.award_hasanat(
      p_user_id,
      v_reward_hasanat,
      'badge_unlock',
      'badge_' || p_badge_id
    );
  end if;

  return true;
end;
$$;

grant execute on function public.unlock_badge(uuid, text) to authenticated;

-- ============================================================
-- 4. HELPER: consecutive-day streak calculator
-- ============================================================
create or replace function public._calc_consecutive_streak(
  p_dates date[],
  p_today date default current_date
)
returns int
language plpgsql
immutable
as $$
declare
  v_cursor date;
  v_streak int := 0;
begin
  if p_dates is null or array_length(p_dates, 1) is null then
    return 0;
  end if;

  if p_today = any(p_dates) then
    v_cursor := p_today;
  elsif (p_today - 1) = any(p_dates) then
    v_cursor := p_today - 1;
  else
    return 0;
  end if;

  while v_cursor = any(p_dates) and v_streak < 400 loop
    v_streak := v_streak + 1;
    v_cursor := v_cursor - 1;
  end loop;

  return v_streak;
end;
$$;

-- ============================================================
-- 5. RPC: get_user_badge_context(p_user_id uuid)
--    Single fast round-trip returning all live counters & recent
--    daily facts for 100% server-aligned badge progress.
-- ============================================================
create or replace function public.get_user_badge_context(
  p_user_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := current_date;
  v_week_start date := current_date - 6;
  v_month_start date := current_date - 29;
  v_history_start date := current_date - 400;

  v_overall_dates date[];
  v_fajr_cong_dates date[];
  v_all_five_dates date[];
  v_qiyam_dates date[];
  v_athkar_dates date[];

  v_overall_streak int := 0;
  v_longest_streak int := 0;
  v_fajr_congregation_streak int := 0;
  v_all_prayers_on_time int := 0;
  v_qiyam_streak int := 0;
  v_qiyam_habit_streak int := 0;
  v_athkar_streak int := 0;
  v_athkar_habit_streak int := 0;
  v_total_hasanat bigint := 0;

  v_weekly_prayers_count int := 0;
  v_fajr_mosque_days int := 0;
  v_weekly_jamaah_count int := 0;
  v_weekly_mosque_count int := 0;
  v_weekly_prayer_hasanat bigint := 0;
  v_weekly_tx_hasanat bigint := 0;
  v_monthly_jamaah_count int := 0;

  v_best_daily_sunnah_rakat int := 0;
  v_has_duha_recent boolean := false;
  v_duha_days_week int := 0;
  v_recent_day_facts jsonb := '{}'::jsonb;
begin
  -- Strict authorization check
  if auth.role() is distinct from 'service_role'
     and auth.uid() is distinct from p_user_id then
    raise exception 'Unauthorized';
  end if;

  -- Profile summary (total hasanat & longest streak)
  select
    coalesce(total_hasanat, 0),
    coalesce(longest_streak, 0)
  into v_total_hasanat, v_longest_streak
  from public.profiles
  where id = p_user_id;

  -- Overall streak dates (any recorded prayer including mosque + protected days)
  select array_agg(distinct d order by d desc)
  into v_overall_dates
  from (
    select pl.date as d
    from public.prayer_logs pl
    where pl.user_id = p_user_id
      and pl.date >= v_history_start
      and pl.status in ('mosque', 'congregation', 'individual')
    union
    select sp.date as d
    from public.streak_protections sp
    where sp.user_id = p_user_id
      and sp.date >= v_history_start
  ) s;

  v_overall_streak := public._calc_consecutive_streak(v_overall_dates, v_today);
  v_longest_streak := greatest(coalesce(v_longest_streak, 0), v_overall_streak);

  -- Fajr congregation / mosque streak
  select array_agg(distinct pl.date order by pl.date desc)
  into v_fajr_cong_dates
  from public.prayer_logs pl
  where pl.user_id = p_user_id
    and pl.date >= v_history_start
    and pl.prayer = 'fajr'
    and pl.status in ('mosque', 'congregation');

  v_fajr_congregation_streak :=
    public._calc_consecutive_streak(v_fajr_cong_dates, v_today);

  -- All 5 prayers recorded on time streak
  select array_agg(d order by d desc)
  into v_all_five_dates
  from (
    select pl.date as d
    from public.prayer_logs pl
    where pl.user_id = p_user_id
      and pl.date >= v_history_start
      and pl.status in ('mosque', 'congregation', 'individual')
    group by pl.date
    having count(distinct pl.prayer) = 5
  ) full_days;

  v_all_prayers_on_time :=
    public._calc_consecutive_streak(v_all_five_dates, v_today);

  -- Qiyam streak (from qiyam_logs + habit_streaks)
  select array_agg(distinct ql.date order by ql.date desc)
  into v_qiyam_dates
  from public.qiyam_logs ql
  where ql.user_id = p_user_id
    and ql.date >= v_history_start
    and (
      ql.prayed_witr = true
      or ql.prayed_shaf = true
      or ql.qiyam_prayed = true
      or coalesce(ql.tahajjud_rakat, 0) > 0
    );

  select coalesce(max(hs.current_streak), 0)
  into v_qiyam_habit_streak
  from public.habit_streaks hs
  where hs.user_id = p_user_id
    and hs.habit_key = 'qiyam'
    and hs.last_active_date >= v_today - 1;

  v_qiyam_streak := greatest(
    public._calc_consecutive_streak(v_qiyam_dates, v_today),
    coalesce(v_qiyam_habit_streak, 0)
  );

  -- Athkar streak (from user_athkar_logs + habit_streaks)
  select array_agg(distinct ual.date order by ual.date desc)
  into v_athkar_dates
  from public.user_athkar_logs ual
  where ual.user_id = p_user_id
    and ual.date >= v_history_start
    and ual.completed = true;

  select coalesce(max(hs.current_streak), 0)
  into v_athkar_habit_streak
  from public.habit_streaks hs
  where hs.user_id = p_user_id
    and hs.habit_key in ('morning_athkar', 'evening_athkar', 'after_prayer_athkar')
    and hs.last_active_date >= v_today - 1;

  v_athkar_streak := greatest(
    public._calc_consecutive_streak(v_athkar_dates, v_today),
    coalesce(v_athkar_habit_streak, 0)
  );

  -- Rolling 7-day & 30-day prayer counters (single pass)
  select
    count(*) filter (
      where pl.date >= v_week_start
        and pl.status in ('mosque', 'congregation', 'individual')
    )::int,
    count(distinct pl.date) filter (
      where pl.date >= v_week_start
        and pl.prayer = 'fajr'
        and pl.status = 'mosque'
    )::int,
    count(*) filter (
      where pl.date >= v_week_start
        and pl.status in ('mosque', 'congregation')
    )::int,
    count(*) filter (
      where pl.date >= v_week_start
        and pl.status = 'mosque'
    )::int,
    coalesce(sum(pl.hasanat) filter (where pl.date >= v_week_start), 0),
    count(*) filter (
      where pl.status in ('mosque', 'congregation')
    )::int
  into
    v_weekly_prayers_count,
    v_fajr_mosque_days,
    v_weekly_jamaah_count,
    v_weekly_mosque_count,
    v_weekly_prayer_hasanat,
    v_monthly_jamaah_count
  from public.prayer_logs pl
  where pl.user_id = p_user_id
    and pl.date between v_month_start and v_today;

  -- Non-prayer worship hasanat in last 7 days (excludes badge_unlock rewards)
  select coalesce(sum(t.amount), 0)
  into v_weekly_tx_hasanat
  from public.transactions t
  where t.user_id = p_user_id
    and t.amount > 0
    and t.type in ('qiyam', 'sunnah', 'dhikr')
    and t.created_at::date between v_week_start and v_today;

  -- Qiyam / Sunnah / Duha stats over last 7 days
  select
    coalesce(max(
      greatest(
        coalesce(ql.sunnah_rakat, 0),
        coalesce(ql.fajr_sunnah, 0)
          + coalesce(ql.dhuhr_sunnah, 0)
          + coalesce(ql.asr_sunnah, 0)
          + coalesce(ql.maghrib_sunnah, 0)
          + coalesce(ql.isha_sunnah, 0)
      )
    ), 0)::int,
    coalesce(bool_or(ql.prayed_duha), false),
    count(distinct ql.date) filter (where ql.prayed_duha = true)::int
  into
    v_best_daily_sunnah_rakat,
    v_has_duha_recent,
    v_duha_days_week
  from public.qiyam_logs ql
  where ql.user_id = p_user_id
    and ql.date between v_week_start and v_today;

  -- Daily fact sets for compound badge evaluation (last 7 days)
  with raw_facts as (
    select
      to_char(pl.date, 'YYYY-MM-DD') as day_key,
      pl.prayer || '_mosque' as fact
    from public.prayer_logs pl
    where pl.user_id = p_user_id
      and pl.date between v_week_start and v_today
      and pl.status = 'mosque'

    union all

    select
      to_char(pl.date, 'YYYY-MM-DD') as day_key,
      pl.prayer || '_congregation' as fact
    from public.prayer_logs pl
    where pl.user_id = p_user_id
      and pl.date between v_week_start and v_today
      and pl.status in ('mosque', 'congregation')

    union all

    select
      to_char(pl.date, 'YYYY-MM-DD') as day_key,
      pl.prayer || '_individual' as fact
    from public.prayer_logs pl
    where pl.user_id = p_user_id
      and pl.date between v_week_start and v_today
      and pl.status = 'individual'

    union all

    select to_char(ql.date, 'YYYY-MM-DD'), 'witr'
    from public.qiyam_logs ql
    where ql.user_id = p_user_id
      and ql.date between v_week_start and v_today
      and ql.prayed_witr = true

    union all

    select to_char(ql.date, 'YYYY-MM-DD'), 'shaf'
    from public.qiyam_logs ql
    where ql.user_id = p_user_id
      and ql.date between v_week_start and v_today
      and ql.prayed_shaf = true

    union all

    select to_char(ql.date, 'YYYY-MM-DD'), 'duha'
    from public.qiyam_logs ql
    where ql.user_id = p_user_id
      and ql.date between v_week_start and v_today
      and ql.prayed_duha = true

    union all

    select to_char(ql.date, 'YYYY-MM-DD'), 'qiyam'
    from public.qiyam_logs ql
    where ql.user_id = p_user_id
      and ql.date between v_week_start and v_today
      and (ql.qiyam_prayed = true or coalesce(ql.tahajjud_rakat, 0) > 0)

    union all

    select to_char(ql.date, 'YYYY-MM-DD'), 'dua'
    from public.qiyam_logs ql
    where ql.user_id = p_user_id
      and ql.date between v_week_start and v_today
      and (ql.dua_done = true or coalesce(ql.dua_count, 0) > 0)
  ),
  grouped_facts as (
    select
      day_key,
      jsonb_agg(distinct fact order by fact) as facts
    from raw_facts
    group by day_key
  )
  select coalesce(jsonb_object_agg(day_key, facts), '{}'::jsonb)
  into v_recent_day_facts
  from grouped_facts;

  return jsonb_build_object(
    'overall_streak',           coalesce(v_overall_streak, 0),
    'longest_streak',           coalesce(v_longest_streak, 0),
    'total_hasanat',            coalesce(v_total_hasanat, 0),
    'fajr_congregation_streak', coalesce(v_fajr_congregation_streak, 0),
    'fajr_mosque_days',         coalesce(v_fajr_mosque_days, 0),
    'all_prayers_on_time',      coalesce(v_all_prayers_on_time, 0),
    'qiyam_streak',             coalesce(v_qiyam_streak, 0),
    'athkar_streak',            coalesce(v_athkar_streak, 0),
    'weekly_prayers_count',     coalesce(v_weekly_prayers_count, 0),
    'weekly_mosque_count',      coalesce(v_weekly_mosque_count, 0),
    'weekly_jamaah_count',      coalesce(v_weekly_jamaah_count, 0),
    'weekly_hasanat',           coalesce(v_weekly_prayer_hasanat, 0) + coalesce(v_weekly_tx_hasanat, 0),
    'monthly_jamaah_count',     coalesce(v_monthly_jamaah_count, 0),
    'best_daily_sunnah_rakat',  coalesce(v_best_daily_sunnah_rakat, 0),
    'has_duha_recent',          coalesce(v_has_duha_recent, false),
    'duha_days_week',           coalesce(v_duha_days_week, 0),
    'recent_day_facts',         coalesce(v_recent_day_facts, '{}'::jsonb),
    'computed_at',              now()
  );
end;
$$;

grant execute on function public.get_user_badge_context(uuid) to authenticated;
