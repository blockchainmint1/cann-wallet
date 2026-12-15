CREATE TABLE public.starter_txc_grants (
  address text PRIMARY KEY,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'sent', 'failed')),
  day date NOT NULL,
  amount_sats bigint NOT NULL CHECK (amount_sats > 0),
  txid text,
  raw_tx text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.starter_txc_grants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.starter_txc_grants FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT ON TABLE public.starter_txc_grants TO service_role;
CREATE INDEX starter_txc_grants_day_idx ON public.starter_txc_grants (day);
CREATE INDEX starter_txc_grants_updated_at_idx ON public.starter_txc_grants (updated_at);

CREATE TABLE public.starter_txc_lock (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  holder text,
  expires_at timestamptz
);
ALTER TABLE public.starter_txc_lock ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.starter_txc_lock FROM PUBLIC, anon, authenticated, service_role;
INSERT INTO public.starter_txc_lock (id) VALUES (true);

-- Claim the one grant an address may ever have. 'ok' = a place was taken now;
-- 'exists' = this address already has a pending or sent grant.
CREATE OR REPLACE FUNCTION public.claim_starter_txc_grant(p_address text, p_amount bigint, p_daily integer, p_minute integer)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  d date := (now() AT TIME ZONE 'utc')::date;
  cur text;
BEGIN
  IF p_address IS NULL OR length(p_address) < 26 OR length(p_address) > 41
     OR p_amount IS NULL OR p_amount < 1 OR p_daily IS NULL OR p_daily < 1
     OR p_minute IS NULL OR p_minute < 1 THEN
    RETURN 'refused';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('starter_txc_grants'));
  SELECT status INTO cur FROM public.starter_txc_grants WHERE address = p_address;
  IF cur IN ('pending', 'sent') THEN
    RETURN 'exists';
  END IF;
  IF (SELECT count(*) FROM public.starter_txc_grants WHERE day = d AND status IN ('pending', 'sent')) >= p_daily THEN
    RETURN 'day_full';
  END IF;
  IF (SELECT count(*) FROM public.starter_txc_grants WHERE status IN ('pending', 'sent') AND updated_at > now() - interval '1 minute') >= p_minute THEN
    RETURN 'busy';
  END IF;
  INSERT INTO public.starter_txc_grants (address, status, day, amount_sats)
    VALUES (p_address, 'pending', d, p_amount)
    ON CONFLICT (address) DO UPDATE
      SET status = 'pending', day = d, amount_sats = p_amount, txid = NULL, raw_tx = NULL, updated_at = now()
      WHERE public.starter_txc_grants.status = 'failed';
  RETURN 'ok';
END;
$$;

-- Save the signed transaction before it is broadcast. Only once per grant.
CREATE OR REPLACE FUNCTION public.starter_txc_record_tx(p_address text, p_txid text, p_raw text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE n integer;
BEGIN
  IF p_txid IS NULL OR p_txid !~ '^[0-9a-f]{64}$' OR p_raw IS NULL OR p_raw !~ '^[0-9a-f]+$' OR length(p_raw) > 20000 THEN
    RETURN false;
  END IF;
  UPDATE public.starter_txc_grants SET txid = p_txid, raw_tx = p_raw, updated_at = now()
    WHERE address = p_address AND status = 'pending' AND txid IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 1;
END;
$$;

CREATE OR REPLACE FUNCTION public.starter_txc_mark_sent(p_address text, p_txid text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE n integer;
BEGIN
  UPDATE public.starter_txc_grants SET status = 'sent', updated_at = now()
    WHERE address = p_address AND status = 'pending' AND txid = p_txid;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 1;
END;
$$;

-- Only a grant for which no transaction was ever signed can be released for a later retry.
CREATE OR REPLACE FUNCTION public.starter_txc_mark_failed(p_address text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE n integer;
BEGIN
  UPDATE public.starter_txc_grants SET status = 'failed', updated_at = now()
    WHERE address = p_address AND status = 'pending' AND txid IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 1;
END;
$$;

CREATE OR REPLACE FUNCTION public.acquire_starter_txc_lock(p_holder text, p_ttl_seconds integer)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE n integer;
BEGIN
  IF p_holder IS NULL OR length(p_holder) < 8 OR p_ttl_seconds IS NULL OR p_ttl_seconds < 1 OR p_ttl_seconds > 300 THEN
    RETURN false;
  END IF;
  UPDATE public.starter_txc_lock SET holder = p_holder, expires_at = now() + make_interval(secs => p_ttl_seconds)
    WHERE id AND (holder IS NULL OR expires_at IS NULL OR expires_at < now());
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 1;
END;
$$;

CREATE OR REPLACE FUNCTION public.release_starter_txc_lock(p_holder text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.starter_txc_lock SET holder = NULL, expires_at = NULL WHERE id AND holder = p_holder;
END;
$$;

REVOKE ALL ON FUNCTION public.claim_starter_txc_grant(text, bigint, integer, integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.starter_txc_record_tx(text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.starter_txc_mark_sent(text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.starter_txc_mark_failed(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.acquire_starter_txc_lock(text, integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.release_starter_txc_lock(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_starter_txc_grant(text, bigint, integer, integer) TO service_role;
GRANT EXECUTE ON FUNCTION public.starter_txc_record_tx(text, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.starter_txc_mark_sent(text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.starter_txc_mark_failed(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.acquire_starter_txc_lock(text, integer) TO service_role;
GRANT EXECUTE ON FUNCTION public.release_starter_txc_lock(text) TO service_role;