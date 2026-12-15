CREATE TABLE public.stripe_onramp_sessions (
  reference uuid PRIMARY KEY,
  owner_address text NOT NULL,
  deposit_address text NOT NULL,
  session_id text UNIQUE,
  status text NOT NULL DEFAULT 'creating',
  livemode boolean,
  source_amount text,
  source_currency text,
  destination_amount text,
  destination_currency text NOT NULL,
  destination_network text NOT NULL,
  transaction_id text,
  stripe_created_at bigint,
  last_event_created bigint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT stripe_onramp_owner_valid CHECK (owner_address ~ '^T[1-9A-HJ-NP-Za-km-z]{25,40}$'),
  CONSTRAINT stripe_onramp_deposit_valid CHECK (deposit_address ~ '^0x[0-9a-fA-F]{40}$'),
  CONSTRAINT stripe_onramp_destination_valid CHECK (destination_currency = 'usdc' AND destination_network IN ('base', 'ethereum')),
  CONSTRAINT stripe_onramp_status_valid CHECK (status IN ('creating', 'creation_failed', 'initialized', 'rejected', 'requires_payment', 'fulfillment_processing', 'fulfillment_complete', 'error', 'needs_review'))
);
REVOKE ALL ON TABLE public.stripe_onramp_sessions FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT, INSERT, UPDATE ON TABLE public.stripe_onramp_sessions TO service_role;
ALTER TABLE public.stripe_onramp_sessions ENABLE ROW LEVEL SECURITY;
CREATE INDEX stripe_onramp_sessions_owner_created_idx ON public.stripe_onramp_sessions (owner_address, created_at DESC);

CREATE TABLE public.stripe_onramp_events (
  event_id text PRIMARY KEY,
  session_id text NOT NULL,
  event_created bigint NOT NULL,
  received_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON TABLE public.stripe_onramp_events FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT, INSERT ON TABLE public.stripe_onramp_events TO service_role;
ALTER TABLE public.stripe_onramp_events ENABLE ROW LEVEL SECURITY;
CREATE INDEX stripe_onramp_events_session_idx ON public.stripe_onramp_events (session_id);

CREATE OR REPLACE FUNCTION public.record_stripe_onramp_event(
  p_event_id text,
  p_event_created bigint,
  p_reference text,
  p_session_id text,
  p_status text,
  p_livemode boolean,
  p_wallet_address text,
  p_source_amount text,
  p_source_currency text,
  p_destination_amount text,
  p_destination_currency text,
  p_destination_network text,
  p_transaction_id text,
  p_session_created bigint
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  s public.stripe_onramp_sessions%ROWTYPE;
  inserted_count integer;
BEGIN
  IF p_event_id IS NULL OR p_event_id NOT LIKE 'evt\_%' OR length(p_event_id) > 160
     OR p_session_id IS NULL OR p_session_id NOT LIKE 'cos\_%' OR length(p_session_id) > 160
     OR p_event_created IS NULL OR p_event_created < 0
     OR p_status IS NULL OR p_status NOT IN ('initialized', 'rejected', 'requires_payment', 'fulfillment_processing', 'fulfillment_complete', 'error') THEN
    RETURN 'refused';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext(p_session_id));
  SELECT * INTO s FROM public.stripe_onramp_sessions WHERE session_id = p_session_id FOR UPDATE;
  IF NOT FOUND AND p_reference IS NOT NULL THEN
    SELECT * INTO s FROM public.stripe_onramp_sessions WHERE reference::text = p_reference FOR UPDATE;
  END IF;
  IF NOT FOUND THEN RETURN 'ignored'; END IF;
  IF s.session_id IS NOT NULL AND s.session_id <> p_session_id THEN RETURN 'ignored'; END IF;

  INSERT INTO public.stripe_onramp_events (event_id, session_id, event_created)
    VALUES (p_event_id, p_session_id, p_event_created)
    ON CONFLICT (event_id) DO NOTHING;
  GET DIAGNOSTICS inserted_count = ROW_COUNT;
  IF inserted_count = 0 THEN RETURN 'duplicate'; END IF;
  IF p_event_created < s.last_event_created THEN RETURN 'stale'; END IF;

  IF (s.livemode IS NOT NULL AND p_livemode IS DISTINCT FROM s.livemode)
     OR p_destination_currency IS DISTINCT FROM 'usdc'
     OR p_destination_network IS DISTINCT FROM s.destination_network
     OR (p_wallet_address IS NOT NULL AND lower(p_wallet_address) <> lower(s.deposit_address)) THEN
    UPDATE public.stripe_onramp_sessions SET
      session_id = p_session_id,
      livemode = p_livemode,
      status = 'needs_review',
      last_event_created = p_event_created,
      updated_at = now()
    WHERE reference = s.reference;
    RETURN 'mismatch';
  END IF;

  UPDATE public.stripe_onramp_sessions SET
    session_id = p_session_id,
    status = p_status,
    livemode = p_livemode,
    source_amount = p_source_amount,
    source_currency = p_source_currency,
    destination_amount = p_destination_amount,
    transaction_id = p_transaction_id,
    stripe_created_at = p_session_created,
    last_event_created = p_event_created,
    updated_at = now()
  WHERE reference = s.reference;
  RETURN 'ok';
END;
$$;
REVOKE ALL ON FUNCTION public.record_stripe_onramp_event(text, bigint, text, text, text, boolean, text, text, text, text, text, text, text, bigint) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_stripe_onramp_event(text, bigint, text, text, text, boolean, text, text, text, text, text, text, text, bigint) TO service_role;