-- ============================================================
-- 024 — App Versions & In-App Update Checking
-- ============================================================
-- Stores released app versions per platform so clients can check
-- for optional or mandatory updates (e.g. GitHub Releases APKs).
-- Reads are public (needed on SplashPage before login); writes
-- require service_role (automated via GitHub Actions CI/CD).

CREATE TABLE IF NOT EXISTS public.app_versions (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  platform      text NOT NULL CHECK (platform IN ('android', 'ios')),
  version       text NOT NULL,
  version_code  int  NOT NULL,
  download_url  text NOT NULL,
  release_notes text DEFAULT '',
  force_update  boolean NOT NULL DEFAULT false,
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS app_versions_platform_code_idx
  ON public.app_versions (platform, version_code DESC, created_at DESC);

ALTER TABLE public.app_versions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can read app_versions" ON public.app_versions;
CREATE POLICY "Anyone can read app_versions"
  ON public.app_versions
  FOR SELECT
  USING (true);

-- Backward-compatible RPC used by earlier client builds
CREATE OR REPLACE FUNCTION public.check_app_update(
  p_platform     text,
  p_current_code int
)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH newer AS (
    SELECT
      version,
      version_code,
      download_url,
      coalesce(release_notes, '') AS release_notes,
      force_update,
      created_at
    FROM public.app_versions
    WHERE platform = p_platform
      AND version_code > p_current_code
  ),
  latest AS (
    SELECT *
    FROM newer
    ORDER BY version_code DESC, created_at DESC
    LIMIT 1
  )
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM latest) THEN (
      SELECT jsonb_build_object(
        'version', l.version,
        'version_code', l.version_code,
        'download_url', l.download_url,
        'release_notes', l.release_notes,
        'force', EXISTS (SELECT 1 FROM newer WHERE force_update = true)
      )
      FROM latest l
    )
    ELSE NULL
  END;
$$;

GRANT EXECUTE ON FUNCTION public.check_app_update(text, int) TO anon, authenticated;
