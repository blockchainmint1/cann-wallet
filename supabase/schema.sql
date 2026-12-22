--
-- PostgreSQL database dump
--

\restrict B8rVmDVoHf7JsgblQQVSKhf1nTmD1jqQXDgf7uADGFQligcydqb7PzyM6r0AmhT

-- Dumped from database version 17.12
-- Dumped by pg_dump version 18.7

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA public;


--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA public IS 'standard public schema';


--
-- Name: app_role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.app_role AS ENUM (
    'admin',
    'user',
    'gatekeeper'
);


--
-- Name: claim_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.claim_status AS ENUM (
    'pending',
    'minted',
    'failed'
);


--
-- Name: event_visibility; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.event_visibility AS ENUM (
    'public',
    'unlisted',
    'private'
);


--
-- Name: org_role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.org_role AS ENUM (
    'owner',
    'admin',
    'staff'
);


--
-- Name: acquire_pop_mint_lock(text, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.acquire_pop_mint_lock(p_holder text, p_ttl_seconds integer DEFAULT 90) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE got boolean;
BEGIN
  UPDATE public.pop_mint_lock
     SET holder = p_holder,
         locked_until = now() + make_interval(secs => p_ttl_seconds),
         updated_at = now()
   WHERE id = 1
     AND (holder IS NULL OR holder = p_holder OR locked_until <= now())
  RETURNING true INTO got;
  RETURN COALESCE(got, false);
END;
$$;


--
-- Name: acquire_starter_txc_lock(text, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.acquire_starter_txc_lock(p_holder text, p_ttl_seconds integer) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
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


--
-- Name: audit_checkin_guests(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.audit_checkin_guests() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
 IF NEW.guest_count < 0 OR NEW.guest_count > 20 THEN RAISE EXCEPTION 'At most 20 guests per pass'; END IF;
 IF OLD.checked_in_at IS NOT NULL AND NEW.guest_count IS DISTINCT FROM OLD.guest_count THEN
   IF NEW.checked_in_by IS NULL OR NOT public.has_role(NEW.checked_in_by,'admin') THEN RAISE EXCEPTION 'Only an administrator can adjust checked-in guests'; END IF;
   INSERT INTO public.checkin_adjustments(signup_id,actor_id,previous_guests,new_guests) VALUES(NEW.id,NEW.checked_in_by,OLD.guest_count,NEW.guest_count);
 END IF;
 RETURN NEW;
END $$;


--
-- Name: claim_nectarpay_sync(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_nectarpay_sync(p_minutes integer DEFAULT 10) RETURNS boolean
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  UPDATE nectarpay_sync_state
     SET running_until = now() + make_interval(mins => p_minutes)
   WHERE id = 1
     AND (running_until IS NULL OR running_until < now())
  RETURNING true;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: pop_awards; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pop_awards (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email text NOT NULL,
    wallet_address text NOT NULL,
    amount numeric NOT NULL,
    source text NOT NULL,
    source_id text,
    status text DEFAULT 'pending'::text NOT NULL,
    tx_hash text,
    error text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL,
    claimed_at timestamp with time zone,
    label text,
    CONSTRAINT pop_awards_amount_check CHECK ((amount > (0)::numeric)),
    CONSTRAINT pop_awards_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'sending'::text, 'sent'::text, 'failed'::text])))
);


--
-- Name: claim_pop_award(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_pop_award(p_award_id uuid) RETURNS SETOF public.pop_awards
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  RETURN QUERY
  UPDATE public.pop_awards
     SET status = 'sending',
         error = NULL,
         claimed_at = now()
   WHERE id = p_award_id
     AND (
       status IN ('pending', 'failed')
       OR (status = 'sending' AND claimed_at < now() - interval '10 minutes')
     )
  RETURNING *;
END;
$$;


--
-- Name: claim_starter_txc_grant(text, bigint, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_starter_txc_grant(p_address text, p_amount bigint, p_daily integer, p_minute integer) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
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


--
-- Name: claim_usdc_registration_slot(text, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_usdc_registration_slot(p_owner text, p_daily integer, p_minute integer) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  d date := (now() AT TIME ZONE 'utc')::date;
BEGIN
  IF p_owner IS NULL OR length(p_owner) < 26 OR length(p_owner) > 41
     OR p_daily IS NULL OR p_daily < 1 OR p_minute IS NULL OR p_minute < 1 THEN
    RETURN 'refused';
  END IF;
  -- One claim at a time, so two wallets cannot both take the last place.
  PERFORM pg_advisory_xact_lock(hashtext('usdc_registration_slots'));
  IF EXISTS (SELECT 1 FROM public.usdc_registration_slots WHERE day = d AND owner_address = p_owner) THEN
    RETURN 'ok';
  END IF;
  IF (SELECT count(*) FROM public.usdc_registration_slots WHERE day = d) >= p_daily THEN
    RETURN 'day_full';
  END IF;
  IF (SELECT count(*) FROM public.usdc_registration_slots WHERE created_at > now() - interval '1 minute') >= p_minute THEN
    RETURN 'busy';
  END IF;
  INSERT INTO public.usdc_registration_slots (day, owner_address) VALUES (d, p_owner);
  RETURN 'ok';
END;
$$;


--
-- Name: claim_usdc_tsd_attempt(text, text, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_usdc_tsd_attempt(p_owner text, p_step text, p_global integer) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  n integer;
BEGIN
  IF p_owner IS NULL OR length(p_owner) < 26 OR length(p_owner) > 41
     OR p_global IS NULL OR p_global < 1 OR p_step IS NULL OR p_step NOT IN ('nonce', 'register') THEN
    RETURN 'refused';
  END IF;
  -- One claim at a time, so the per-minute allowance cannot be overshot.
  PERFORM pg_advisory_xact_lock(hashtext('usdc_tsd_attempts'));
  IF p_step = 'register' THEN
    -- Allowed once, and only for an attempt this wallet started in the last five minutes.
    UPDATE public.usdc_tsd_attempts SET registered = true
      WHERE owner_address = p_owner AND registered = false AND started_at > now() - interval '5 minutes';
    GET DIAGNOSTICS n = ROW_COUNT;
    RETURN CASE WHEN n = 1 THEN 'ok' ELSE 'wait' END;
  END IF;
  IF EXISTS (SELECT 1 FROM public.usdc_tsd_attempts WHERE owner_address = p_owner AND started_at > now() - interval '1 minute') THEN
    RETURN 'wait';
  END IF;
  IF (SELECT count(*) FROM public.usdc_tsd_attempts WHERE started_at > now() - interval '1 minute') >= p_global THEN
    RETURN 'busy';
  END IF;
  INSERT INTO public.usdc_tsd_attempts (owner_address, started_at, registered) VALUES (p_owner, now(), false)
    ON CONFLICT (owner_address) DO UPDATE SET started_at = now(), registered = false;
  RETURN 'ok';
END;
$$;


--
-- Name: consume_qr_code(uuid, uuid, double precision, double precision); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.consume_qr_code(p_code_id uuid, p_user_id uuid, p_lat double precision, p_lng double precision) RETURNS uuid
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE c public.qr_codes; redemption_id uuid;
BEGIN
  SELECT * INTO c FROM public.qr_codes WHERE id = p_code_id FOR UPDATE;
  IF NOT FOUND OR NOT c.active OR c.expires_at <= now() THEN RAISE EXCEPTION 'Code unavailable'; END IF;
  IF c.single_use AND c.use_count >= 1 THEN RAISE EXCEPTION 'This code has already been claimed'; END IF;
  INSERT INTO public.qr_redemptions(code_id,user_id,pop_amount,status,lat,lng)
    VALUES(c.id,p_user_id,c.pop_reward,'pending',p_lat,p_lng) RETURNING id INTO redemption_id;
  UPDATE public.qr_codes SET use_count = use_count + 1 WHERE id = c.id;
  RETURN redemption_id;
END $$;


--
-- Name: delete_email(text, bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_email(queue_name text, message_id bigint) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pgmq'
    AS $$
BEGIN
  RETURN pgmq.delete(queue_name, message_id);
EXCEPTION WHEN undefined_table THEN
  RETURN FALSE;
END;
$$;


--
-- Name: email_queue_dispatch(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.email_queue_dispatch() RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pgmq.q_auth_emails)
     AND NOT EXISTS (SELECT 1 FROM pgmq.q_transactional_emails) THEN
    BEGIN
      -- Serialize disarm against email_queue_wake on a shared advisory lock, then
      -- re-read under it: an enqueue racing the unschedule either committed (we
      -- see its row and leave the cron) or waits and re-arms after we commit.
      PERFORM pg_catalog.pg_advisory_xact_lock(7700000000000001);
      IF EXISTS (SELECT 1 FROM pgmq.q_auth_emails)
         OR EXISTS (SELECT 1 FROM pgmq.q_transactional_emails) THEN
        RETURN;
      END IF;
      PERFORM cron.unschedule('process-email-queue');
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'email_queue_dispatch: cron unschedule failed: %', SQLERRM;
    END;
    RETURN;
  END IF;

  IF (SELECT retry_after_until FROM public.email_send_state WHERE id = 1) > now() THEN
    RETURN;
  END IF;

  PERFORM net.http_post(
    url := 'https://project--b8b9779f-344d-4518-a3e5-793851a03a68.lovable.app/lovable/email/queue/process',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Lovable-Context', 'cron',
      'Authorization', 'Bearer ' || (
        SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'email_queue_service_role_key'
      )
    ),
    body := '{}'::jsonb
  );
END;
$$;


--
-- Name: email_queue_wake(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.email_queue_wake() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $_$
BEGIN
  -- Runs inside the enqueue transaction; the outer handler guarantees nothing
  -- below can roll back the customer's email. Shared advisory lock serializes
  -- arming against email_queue_dispatch's disarm.
  PERFORM pg_catalog.pg_advisory_xact_lock(7700000000000001);
  IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'process-email-queue') THEN
    BEGIN
      PERFORM cron.schedule('process-email-queue', '5 seconds', $cron$ SELECT public.email_queue_dispatch(); $cron$);
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'email_queue_wake: cron schedule failed: %', SQLERRM;
    END;
  END IF;

  BEGIN
    PERFORM net.http_post(
      url := 'https://project--b8b9779f-344d-4518-a3e5-793851a03a68.lovable.app/lovable/email/queue/process',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Lovable-Context', 'cron',
        'Authorization', 'Bearer ' || (
          SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'email_queue_service_role_key'
        )
      ),
      body := '{}'::jsonb
    );
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'email_queue_wake failed (enqueue preserved): %', SQLERRM;
  RETURN NULL;
END;
$_$;


--
-- Name: enforce_reward_ledger_balance(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enforce_reward_ledger_balance() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE p public.reward_programs; have numeric;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(NEW.wallet_address, 0));
  SELECT * INTO p FROM public.reward_programs WHERE id = NEW.program_id FOR UPDATE;
  IF NOT FOUND OR NOT p.enabled THEN RAISE EXCEPTION 'Rewards program unavailable'; END IF;
  IF NEW.reason = 'earn' THEN
    IF NEW.amount <= 0 THEN RAISE EXCEPTION 'Invalid reward amount'; END IF;
    IF NEW.kind = 'community' AND (p.community_status <> 'approved' OR p.market_slug IS NULL OR p.community_balance - NEW.amount < -p.community_credit_limit) THEN
      NEW.kind := 'store'; NEW.market_slug := NULL;
    END IF;
  ELSE
    IF NEW.amount >= 0 THEN RAISE EXCEPTION 'Invalid redemption amount'; END IF;
    IF NEW.kind = 'community' AND (p.community_status <> 'approved' OR p.market_slug IS NULL) THEN RAISE EXCEPTION 'Community rewards unavailable'; END IF;
    SELECT COALESCE(sum(amount),0) INTO have FROM public.reward_ledger
      WHERE wallet_address = NEW.wallet_address AND kind = NEW.kind AND
      ((NEW.kind = 'store' AND program_id = NEW.program_id) OR (NEW.kind = 'community' AND market_slug = p.market_slug));
    IF have + NEW.amount < 0 THEN RAISE EXCEPTION 'Rewards must cover the whole bill'; END IF;
  END IF;
  IF NEW.kind = 'community' THEN
    NEW.market_slug := p.market_slug;
    UPDATE public.reward_programs SET community_balance = community_balance - NEW.amount WHERE id = p.id;
  ELSE NEW.market_slug := NULL;
  END IF;
  RETURN NEW;
END $$;


--
-- Name: enqueue_email(text, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enqueue_email(queue_name text, payload jsonb) RETURNS bigint
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pgmq'
    AS $$
BEGIN
  RETURN pgmq.send(queue_name, payload);
EXCEPTION WHEN undefined_table THEN
  PERFORM pgmq.create(queue_name);
  RETURN pgmq.send(queue_name, payload);
END;
$$;


--
-- Name: event_signups_apply_defaults(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.event_signups_apply_defaults() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  NEW.pop_credits := 10;
  NEW.completed_activities := ARRAY['signup']::text[];
  NEW.status := 'confirmed';
  NEW.checked_in_at := NULL;
  NEW.checked_in_by := NULL;
  NEW.guest_count := LEAST(GREATEST(COALESCE(NEW.guest_count, 0), 0), 20);
  IF NEW.signup_source IS NULL OR length(NEW.signup_source) = 0 THEN
    NEW.signup_source := 'website';
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: handle_new_user(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.handle_new_user() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  INSERT INTO public.profiles (id, display_name)
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(NEW.raw_user_meta_data->>'display_name', ''),
      NULLIF(NEW.raw_user_meta_data->>'full_name', ''),
      split_part(NEW.email, '@', 1)
    )
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_roles (user_id, role)
  VALUES (NEW.id, 'user')
  ON CONFLICT (user_id, role) DO NOTHING;

  -- Auto-claim any email_wallet created for this email pre-signup
  IF NEW.email IS NOT NULL THEN
    UPDATE public.email_wallets
    SET claimed_by_user_id = NEW.id,
        claimed_at = now()
    WHERE email = lower(NEW.email)
      AND claimed_by_user_id IS NULL;
  END IF;

  RETURN NEW;
END;
$$;


--
-- Name: has_org_role(uuid, uuid, public.org_role[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.has_org_role(_user_id uuid, _org_id uuid, _roles public.org_role[]) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.organization_members
    WHERE user_id = _user_id
      AND org_id  = _org_id
      AND role = ANY(_roles)
  )
$$;


--
-- Name: has_role(uuid, public.app_role); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.has_role(_user_id uuid, _role public.app_role) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO 'public'
    AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = _user_id AND role = _role
  )
$$;


--
-- Name: is_org_member(uuid, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.is_org_member(_user_id uuid, _org_id uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.organization_members
    WHERE user_id = _user_id
      AND org_id  = _org_id
  )
$$;


--
-- Name: move_to_dlq(text, text, bigint, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.move_to_dlq(source_queue text, dlq_name text, message_id bigint, payload jsonb) RETURNS bigint
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pgmq'
    AS $$
DECLARE new_id BIGINT;
BEGIN
  SELECT pgmq.send(dlq_name, payload) INTO new_id;
  PERFORM pgmq.delete(source_queue, message_id);
  RETURN new_id;
EXCEPTION WHEN undefined_table THEN
  BEGIN
    PERFORM pgmq.create(dlq_name);
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;
  SELECT pgmq.send(dlq_name, payload) INTO new_id;
  BEGIN
    PERFORM pgmq.delete(source_queue, message_id);
  EXCEPTION WHEN undefined_table THEN
    NULL;
  END;
  RETURN new_id;
END;
$$;


--
-- Name: nfc_card_payments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.nfc_card_payments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    card_id uuid NOT NULL,
    invoice_id text NOT NULL,
    merchant_name text,
    amount_usd numeric NOT NULL,
    tsd_amount numeric NOT NULL,
    recipient text NOT NULL,
    status text NOT NULL,
    reason text,
    txid text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    give_discount_pct numeric,
    give_recipient_address text,
    give_recipient_name text
);


--
-- Name: nfc_claim_approval(uuid, text, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.nfc_claim_approval(p_payment uuid, p_chat text, p_approve boolean) RETURNS SETOF public.nfc_card_payments
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  RETURN QUERY UPDATE nfc_card_payments p
     SET status = CASE WHEN p_approve THEN 'sending' ELSE 'declined' END,
         reason = CASE WHEN p_approve THEN NULL ELSE 'Owner declined' END
     FROM nfc_cards c
     JOIN nfc_wallet_telegram w ON w.owner_address = c.owner_address
   WHERE p.id = p_payment AND c.id = p.card_id AND w.tg_chat_id = p_chat
     AND p.status = 'approval_required' AND p.created_at > now() - interval '15 minutes'
     AND c.enabled AND c.killed_at IS NULL
  RETURNING p.*;
END $$;


--
-- Name: nfc_record_pin(uuid, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.nfc_record_pin(p_card uuid, p_ok boolean) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE n integer;
BEGIN
  IF p_ok THEN UPDATE nfc_cards SET pin_fails = 0 WHERE id = p_card RETURNING pin_fails INTO n;
  ELSE UPDATE nfc_cards SET pin_fails = pin_fails + 1 WHERE id = p_card RETURNING pin_fails INTO n;
  END IF;
  RETURN n;
END $$;


--
-- Name: nfc_reserve_payment(uuid, text, text, numeric, numeric, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.nfc_reserve_payment(p_card uuid, p_invoice text, p_merchant text, p_usd numeric, p_tsd numeric, p_recipient text) RETURNS TABLE(payment_id uuid, status text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE c nfc_cards; spent numeric; st text; pid uuid;
BEGIN
  SELECT * INTO c FROM nfc_cards WHERE id = p_card FOR UPDATE;
  IF NOT FOUND OR NOT c.enabled OR c.killed_at IS NOT NULL THEN RAISE EXCEPTION 'Card is off'; END IF;
  SELECT COALESCE(sum(p.amount_usd),0) INTO spent FROM nfc_card_payments p
    WHERE p.card_id = p_card AND p.created_at > now() - interval '24 hours' AND p.status IN ('sending','sent');
  IF p_usd > c.per_tap_usd OR spent + p_usd > c.daily_usd THEN st := 'approval_required'; ELSE st := 'sending'; END IF;
  INSERT INTO nfc_card_payments AS np (card_id, invoice_id, merchant_name, amount_usd, tsd_amount, recipient, status)
    VALUES (p_card, p_invoice, p_merchant, p_usd, p_tsd, p_recipient, st) RETURNING np.id INTO pid;
  RETURN QUERY SELECT pid, st;
END $$;


--
-- Name: pop_address_rank(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.pop_address_rank(_address text) RETURNS TABLE(rank bigint, total bigint, balance numeric)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  with totals as (
    select wallet_address, sum(amount)::numeric as bal
    from public.pop_awards
    where status in ('sent','pending') and wallet_address is not null
    group by wallet_address
  ), ranked as (
    select wallet_address, bal,
           rank() over (order by bal desc) as r,
           count(*) over () as c
    from totals
  )
  select r, c, bal from ranked where lower(wallet_address) = lower(_address) limit 1;
$$;


--
-- Name: prevent_usdc_receiving_repoint(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.prevent_usdc_receiving_repoint() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
BEGIN
  IF NEW.owner_address IS DISTINCT FROM OLD.owner_address OR NEW.deposit_address IS DISTINCT FROM OLD.deposit_address OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'Permanent USDC receiving details cannot be reassigned';
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: read_email_batch(text, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.read_email_batch(queue_name text, batch_size integer, vt integer) RETURNS TABLE(msg_id bigint, read_ct integer, message jsonb)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pgmq'
    AS $$
BEGIN
  RETURN QUERY SELECT r.msg_id, r.read_ct, r.message FROM pgmq.read(queue_name, vt, batch_size) r;
EXCEPTION WHEN undefined_table THEN
  PERFORM pgmq.create(queue_name);
  RETURN;
END;
$$;


--
-- Name: record_checkin_entitlement(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.record_checkin_entitlement() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$ DECLARE heads integer; rate numeric:=25; source text; BEGIN
IF OLD.checked_in_at IS NULL AND NEW.checked_in_at IS NOT NULL THEN heads:=1+COALESCE(NEW.guest_count,0); source:=NEW.id::text;
ELSIF OLD.checked_in_at IS NOT NULL AND NEW.guest_count>OLD.guest_count THEN heads:=NEW.guest_count-OLD.guest_count; source:=NEW.id::text||':g'||NEW.guest_count::text;
ELSE RETURN NEW; END IF;
SELECT CASE WHEN enabled THEN pop_amount ELSE 0 END INTO rate FROM public.reward_rules WHERE action_key='event_checkin'; rate:=COALESCE(rate,25);
INSERT INTO public.checkin_award_entitlements(signup_id,source_id,heads,amount,wallet_address) VALUES(NEW.id,source,heads,heads*rate,NEW.external_wallet) ON CONFLICT(source_id) DO NOTHING;
RETURN NEW; END $$;


--
-- Name: record_stripe_onramp_event(text, bigint, text, text, text, boolean, text, text, text, text, text, text, text, bigint); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.record_stripe_onramp_event(p_event_id text, p_event_created bigint, p_reference text, p_session_id text, p_status text, p_livemode boolean, p_wallet_address text, p_source_amount text, p_source_currency text, p_destination_amount text, p_destination_currency text, p_destination_network text, p_transaction_id text, p_session_created bigint) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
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
  IF NOT FOUND AND NULLIF(p_reference, '') IS NOT NULL THEN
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
     OR (NULLIF(p_wallet_address, '') IS NOT NULL AND lower(p_wallet_address) <> lower(s.deposit_address)) THEN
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
    source_amount = NULLIF(p_source_amount, ''),
    source_currency = NULLIF(p_source_currency, ''),
    destination_amount = NULLIF(p_destination_amount, ''),
    transaction_id = NULLIF(p_transaction_id, ''),
    stripe_created_at = p_session_created,
    last_event_created = p_event_created,
    updated_at = now()
  WHERE reference = s.reference;
  RETURN 'ok';
END;
$$;


--
-- Name: reject_reward_ledger_mutation(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reject_reward_ledger_mutation() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$ BEGIN RAISE EXCEPTION 'Reward ledger entries are immutable; use a reviewed compensating entry for reconciliation'; END $$;


--
-- Name: release_pop_mint_lock(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.release_pop_mint_lock(p_holder text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  UPDATE public.pop_mint_lock
     SET holder = NULL,
         locked_until = now(),
         updated_at = now()
   WHERE id = 1 AND holder = p_holder;
END;
$$;


--
-- Name: release_starter_txc_lock(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.release_starter_txc_lock(p_holder text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  UPDATE public.starter_txc_lock SET holder = NULL, expires_at = NULL WHERE id AND holder = p_holder;
END;
$$;


--
-- Name: restore_reward_ledger_credit(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.restore_reward_ledger_credit() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(OLD.wallet_address,0));
  IF OLD.kind = 'community' THEN
    UPDATE public.reward_programs SET community_balance = community_balance + OLD.amount WHERE id = OLD.program_id;
  END IF;
  RETURN OLD;
END $$;


--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$;


--
-- Name: starter_txc_mark_failed(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.starter_txc_mark_failed(p_address text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE n integer;
BEGIN
  UPDATE public.starter_txc_grants SET status = 'failed', updated_at = now()
    WHERE address = p_address AND status = 'pending' AND txid IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 1;
END;
$$;


--
-- Name: starter_txc_mark_sent(text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.starter_txc_mark_sent(p_address text, p_txid text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE n integer;
BEGIN
  UPDATE public.starter_txc_grants SET status = 'sent', updated_at = now()
    WHERE address = p_address AND status = 'pending' AND txid = p_txid;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 1;
END;
$$;


--
-- Name: starter_txc_record_tx(text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.starter_txc_record_tx(p_address text, p_txid text, p_raw text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $_$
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
$_$;


--
-- Name: touch_onramp_orders(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.touch_onramp_orders() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;


--
-- Name: upsert_nectarpay_stores(jsonb, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.upsert_nectarpay_stores(p_rows jsonb, p_touch boolean DEFAULT false) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
DECLARE
  v_count integer;
BEGIN
  IF jsonb_typeof(p_rows) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'p_rows must be a JSON array';
  END IF;

  WITH incoming AS (
    SELECT * FROM json_to_recordset(p_rows::json) AS x(
      id text, slug text, name text, category text, description text, logo_url text,
      presence text, listing text, status text,
      street text, city text, region text, postal_code text, country text,
      phone text, website text, hours text,
      accepts text[], lat double precision, lng double precision,
      source_updated_at timestamptz, is_active boolean
    )
  ), applied AS (
    INSERT INTO nectarpay_stores AS t (
      id, slug, name, category, description, logo_url, presence, listing, status,
      street, city, region, postal_code, country, phone, website, hours,
      accepts, lat, lng, pin_source, source_updated_at, is_active
    )
    SELECT
      id, slug, name, category, description, logo_url,
      coalesce(presence, 'physical'), coalesce(listing, 'city_only'), coalesce(status, 'live'),
      street, city, region, postal_code, country, phone, website, hours,
      coalesce(accepts, '{}'), lat, lng,
      CASE WHEN lat IS NOT NULL THEN 'feed' ELSE NULL END,
      source_updated_at, coalesce(is_active, true)
      FROM incoming
     ON CONFLICT (id) DO UPDATE SET
        slug = EXCLUDED.slug,
        name = EXCLUDED.name,
        category = EXCLUDED.category,
        description = EXCLUDED.description,
        logo_url = EXCLUDED.logo_url,
        presence = EXCLUDED.presence,
        listing = EXCLUDED.listing,
        status = EXCLUDED.status,
        street = EXCLUDED.street,
        city = EXCLUDED.city,
        region = EXCLUDED.region,
        postal_code = EXCLUDED.postal_code,
        country = EXCLUDED.country,
        phone = EXCLUDED.phone,
        website = EXCLUDED.website,
        hours = EXCLUDED.hours,
        accepts = EXCLUDED.accepts,
        lat = COALESCE(EXCLUDED.lat, t.lat),
        lng = COALESCE(EXCLUDED.lng, t.lng),
        pin_source = CASE WHEN EXCLUDED.lat IS NOT NULL THEN 'feed' ELSE t.pin_source END,
        source_updated_at = EXCLUDED.source_updated_at,
        is_active = EXCLUDED.is_active
      WHERE t.source_updated_at IS DISTINCT FROM EXCLUDED.source_updated_at
         OR t.is_active IS DISTINCT FROM EXCLUDED.is_active
    RETURNING 1
  )
  SELECT count(*) INTO v_count FROM applied;

  IF p_touch THEN
    UPDATE nectarpay_stores t
       SET last_seen_at = now()
      FROM (SELECT id FROM json_to_recordset(p_rows::json) AS x(id text)) i
     WHERE t.id = i.id;
  END IF;

  RETURN v_count;
END
$$;


--
-- Name: user_owns_email(uuid, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.user_owns_email(_user_id uuid, _email text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.email_wallets
    WHERE claimed_by_user_id = _user_id
      AND lower(email) = lower(_email)
  )
$$;


--
-- Name: app_releases; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.app_releases (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    platform text NOT NULL,
    version text NOT NULL,
    build_number bigint,
    ipfs_cid text,
    download_url text,
    notes text,
    mandatory boolean DEFAULT false NOT NULL,
    released_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT app_releases_platform_check CHECK ((platform = ANY (ARRAY['android'::text, 'ios'::text, 'web'::text])))
);


--
-- Name: blast_campaigns; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.blast_campaigns (
    campaign_id text NOT NULL,
    subject text NOT NULL,
    preview_text text,
    html text NOT NULL,
    from_name text NOT NULL,
    from_email text NOT NULL,
    reply_to text,
    recipients_raw text NOT NULL,
    total_recipients integer DEFAULT 0 NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone,
    finished_at timestamp with time zone,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL
);


--
-- Name: blast_recipients; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.blast_recipients (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    campaign_id text NOT NULL,
    email text NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    ses_message_id text,
    error_message text,
    queued_at timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL
);


--
-- Name: bridge_customers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bridge_customers (
    owner_address text NOT NULL,
    customer_id text NOT NULL,
    virtual_account_id text,
    destination_address text,
    destination_rail text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    receiving_destination text,
    delivery_check_failed_at timestamp with time zone
);


--
-- Name: bridge_pilot_wallets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bridge_pilot_wallets (
    owner_address text NOT NULL,
    note text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: bridge_used_envelopes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bridge_used_envelopes (
    sig text NOT NULL,
    used_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: checkin_adjustments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.checkin_adjustments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    signup_id uuid NOT NULL,
    actor_id uuid NOT NULL,
    previous_guests integer NOT NULL,
    new_guests integer NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: checkin_award_entitlements; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.checkin_award_entitlements (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    signup_id uuid NOT NULL,
    source_id text NOT NULL,
    heads integer NOT NULL,
    amount numeric NOT NULL,
    wallet_address text,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: claims; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claims (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    event_id uuid NOT NULL,
    wallet_address text NOT NULL,
    lat double precision,
    lng double precision,
    base_reward numeric DEFAULT 0 NOT NULL,
    quiz_reward numeric DEFAULT 0 NOT NULL,
    referral_reward numeric DEFAULT 0 NOT NULL,
    total numeric DEFAULT 0 NOT NULL,
    tx_hash text,
    status public.claim_status DEFAULT 'pending'::public.claim_status NOT NULL,
    error text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    qr_payload text,
    scanned_at timestamp with time zone DEFAULT now() NOT NULL,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL
);


--
-- Name: email_send_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_send_log (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    message_id text,
    template_name text NOT NULL,
    recipient_email text NOT NULL,
    status text NOT NULL,
    error_message text,
    metadata jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT email_send_log_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'sent'::text, 'suppressed'::text, 'failed'::text, 'bounced'::text, 'complained'::text, 'dlq'::text])))
);


--
-- Name: email_send_state; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_send_state (
    id integer DEFAULT 1 NOT NULL,
    retry_after_until timestamp with time zone,
    batch_size integer DEFAULT 10 NOT NULL,
    send_delay_ms integer DEFAULT 200 NOT NULL,
    auth_email_ttl_minutes integer DEFAULT 15 NOT NULL,
    transactional_email_ttl_minutes integer DEFAULT 60 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT email_send_state_id_check CHECK ((id = 1))
);


--
-- Name: email_templates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_templates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL,
    subject text,
    preview_text text,
    html text NOT NULL,
    notes text,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: email_unsubscribe_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_unsubscribe_tokens (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    token text NOT NULL,
    email text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    used_at timestamp with time zone
);


--
-- Name: email_wallets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_wallets (
    email text NOT NULL,
    wallet_address text NOT NULL,
    derivation_index bigint NOT NULL,
    claimed_by_user_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    claimed_at timestamp with time zone
);


--
-- Name: event_quiz_questions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_quiz_questions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    event_id uuid NOT NULL,
    question text NOT NULL,
    options jsonb NOT NULL,
    correct_index integer NOT NULL,
    reward numeric DEFAULT 10 NOT NULL,
    "position" integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL
);


--
-- Name: event_rsvps; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_rsvps (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    event_slug text NOT NULL,
    event_name text NOT NULL,
    full_name text NOT NULL,
    email text NOT NULL,
    contact_number text NOT NULL,
    party_size integer DEFAULT 1 NOT NULL,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    heard_from text,
    CONSTRAINT event_rsvps_heard_from_len CHECK (((heard_from IS NULL) OR (length(heard_from) <= 120))),
    CONSTRAINT event_rsvps_party_size_check CHECK (((party_size >= 1) AND (party_size <= 20)))
);


--
-- Name: event_signups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.event_signups (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    full_name text NOT NULL,
    mobile_number text,
    email text NOT NULL,
    instagram_handle text,
    telegram_handle text,
    is_friend boolean DEFAULT false NOT NULL,
    signed_up_at timestamp with time zone DEFAULT now() NOT NULL,
    pop_credits numeric DEFAULT 0 NOT NULL,
    completed_activities text[] DEFAULT '{}'::text[] NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    signup_source text DEFAULT 'website'::text NOT NULL,
    status text DEFAULT 'confirmed'::text NOT NULL,
    checked_in_at timestamp with time zone,
    checked_in_by uuid,
    guest_count integer DEFAULT 0 NOT NULL,
    event_id uuid,
    external_wallet text,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL
);


--
-- Name: events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL,
    description text,
    cover_url text,
    lat double precision NOT NULL,
    lng double precision NOT NULL,
    radius_m integer DEFAULT 200 NOT NULL,
    start_at timestamp with time zone NOT NULL,
    end_at timestamp with time zone NOT NULL,
    base_reward numeric DEFAULT 100 NOT NULL,
    referral_reward numeric DEFAULT 25 NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    qr_active_minutes_before integer DEFAULT 0 NOT NULL,
    slug text,
    time_zone text DEFAULT 'America/Los_Angeles'::text NOT NULL,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL,
    visibility public.event_visibility DEFAULT 'public'::public.event_visibility NOT NULL,
    capacity integer,
    market_slug text,
    CONSTRAINT events_qr_active_minutes_before_check CHECK (((qr_active_minutes_before >= 0) AND (qr_active_minutes_before <= 1440)))
);


--
-- Name: game_plays; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.game_plays (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    email text DEFAULT ''::text NOT NULL,
    game_key text NOT NULL,
    puzzle_date date NOT NULL,
    answers jsonb DEFAULT '[]'::jsonb NOT NULL,
    finished boolean DEFAULT false NOT NULL,
    solved boolean DEFAULT false NOT NULL,
    score integer DEFAULT 0 NOT NULL,
    pop_awarded numeric DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: game_puzzles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.game_puzzles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    game_key text NOT NULL,
    puzzle_date date NOT NULL,
    payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    solution jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: games; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.games (
    key text NOT NULL,
    title text NOT NULL,
    kind text DEFAULT 'daily'::text NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    pop_reward numeric DEFAULT 0 NOT NULL,
    daily_cap_pop numeric DEFAULT 0 NOT NULL,
    settings jsonb DEFAULT '{}'::jsonb NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: give_recipients; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.give_recipients (
    owner_address text NOT NULL,
    charity_code text NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: hme_member_identities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hme_member_identities (
    member_id text NOT NULL,
    user_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: hme_sso_nonces; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.hme_sso_nonces (
    nonce text NOT NULL,
    miner_id text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: market_news; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.market_news (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    market_slug text NOT NULL,
    title text NOT NULL,
    body text,
    link text,
    published_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: market_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.market_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    city text NOT NULL,
    region text,
    country text,
    name text NOT NULL,
    email text NOT NULL,
    why text,
    status text DEFAULT 'new'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT market_requests_status_check CHECK ((status = ANY (ARRAY['new'::text, 'reviewing'::text, 'approved'::text, 'declined'::text])))
);


--
-- Name: merchants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.merchants (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    market_slug text NOT NULL,
    name text NOT NULL,
    category text,
    address text,
    lat double precision,
    lng double precision,
    pop_per_visit integer DEFAULT 5 NOT NULL,
    website text,
    logo_url text,
    is_active boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 100 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: nectarpay_stores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.nectarpay_stores (
    id text NOT NULL,
    slug text,
    name text,
    category text,
    description text,
    logo_url text,
    presence text DEFAULT 'physical'::text NOT NULL,
    listing text DEFAULT 'city_only'::text NOT NULL,
    status text DEFAULT 'live'::text NOT NULL,
    street text,
    city text,
    region text,
    postal_code text,
    country text,
    phone text,
    website text,
    hours text,
    accepts text[] DEFAULT '{}'::text[] NOT NULL,
    lat double precision,
    lng double precision,
    pin_source text,
    source_updated_at timestamp with time zone,
    first_seen_at timestamp with time zone DEFAULT now() NOT NULL,
    last_seen_at timestamp with time zone DEFAULT now() NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    CONSTRAINT nectarpay_stores_pin_source_check CHECK (((pin_source IS NULL) OR (pin_source = ANY (ARRAY['feed'::text, 'geocoded'::text]))))
);


--
-- Name: nectarpay_sync_state; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.nectarpay_sync_state (
    id integer DEFAULT 1 NOT NULL,
    cursor timestamp with time zone,
    last_run_at timestamp with time zone,
    last_ok_at timestamp with time zone,
    last_status text DEFAULT 'never'::text NOT NULL,
    last_error text,
    last_count integer,
    last_removed integer,
    running_until timestamp with time zone,
    CONSTRAINT nectarpay_sync_state_singleton CHECK ((id = 1))
);


--
-- Name: nfc_card_keys; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.nfc_card_keys (
    card_id uuid NOT NULL,
    enc_key text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: nfc_cards; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.nfc_cards (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    owner_address text NOT NULL,
    uid_hash text NOT NULL,
    uid_hint text NOT NULL,
    label text NOT NULL,
    pocket_index integer NOT NULL,
    pocket_address text NOT NULL,
    return_address text NOT NULL,
    pin_hash text NOT NULL,
    pin_salt text NOT NULL,
    pin_fails integer DEFAULT 0 NOT NULL,
    per_tap_usd numeric DEFAULT 100 NOT NULL,
    daily_usd numeric DEFAULT 500 NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    killed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    pin_above_usd numeric DEFAULT 0 NOT NULL,
    CONSTRAINT nfc_cards_pocket_index_check CHECK (((pocket_index >= 0) AND (pocket_index < 1000)))
);


--
-- Name: nfc_wallet_telegram; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.nfc_wallet_telegram (
    owner_address text NOT NULL,
    tg_code text,
    tg_chat_id text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: onramp_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.onramp_orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    wallet_address text NOT NULL,
    asset text DEFAULT 'tsd'::text NOT NULL,
    amount_usd numeric(12,2) NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    provider text DEFAULT 'vectorpay'::text NOT NULL,
    plaid_item_id text,
    plaid_account_id text,
    bank_name text,
    account_mask text,
    reference text DEFAULT upper(substr(replace((gen_random_uuid())::text, '-'::text, ''::text), 1, 10)) NOT NULL,
    failure_reason text,
    txid text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT onramp_orders_amount_usd_check CHECK (((amount_usd > (0)::numeric) AND (amount_usd <= (10000)::numeric)))
);


--
-- Name: organization_members; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.organization_members (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    org_id uuid NOT NULL,
    user_id uuid NOT NULL,
    role public.org_role DEFAULT 'admin'::public.org_role NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: organization_wallet_secrets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.organization_wallet_secrets (
    org_id uuid NOT NULL,
    encrypted_wif text NOT NULL,
    encryption_key_id text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE organization_wallet_secrets; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.organization_wallet_secrets IS 'Server-only: row-level security on with no policies. Read and written only by the service role.';


--
-- Name: organizations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.organizations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    slug text NOT NULL,
    name text NOT NULL,
    tagline text,
    logo_url text,
    accent_color text,
    pop_token_name text,
    pop_token_symbol text,
    txc_property_id integer,
    minter_wallet_address text,
    status text DEFAULT 'active'::text NOT NULL,
    is_featured boolean DEFAULT false NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: pop_balance_mirror; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pop_balance_mirror (
    user_id uuid NOT NULL,
    balance numeric DEFAULT 0 NOT NULL,
    events_attended integer DEFAULT 0 NOT NULL,
    last_synced_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: pop_claims; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pop_claims (
    txid text NOT NULL,
    wallet_address text NOT NULL,
    payer_addresses text[] NOT NULL,
    origin text NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    reason text,
    invoice_id text,
    pop integer,
    attempts integer DEFAULT 0 NOT NULL,
    next_try_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: pop_markets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pop_markets (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    slug text NOT NULL,
    city text NOT NULL,
    region text,
    country text DEFAULT 'USA'::text NOT NULL,
    lat double precision,
    lng double precision,
    status text DEFAULT 'coming_soon'::text NOT NULL,
    hero_copy text,
    org_id uuid,
    launched_at timestamp with time zone,
    sort_order integer DEFAULT 100 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    short_slug text,
    manager_name text,
    manager_title text,
    manager_bio text,
    manager_photo_url text,
    intro text,
    CONSTRAINT pop_markets_status_check CHECK ((status = ANY (ARRAY['live'::text, 'coming_soon'::text])))
);


--
-- Name: pop_mint_lock; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.pop_mint_lock (
    id integer DEFAULT 1 NOT NULL,
    holder text,
    locked_until timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT pop_mint_lock_id_check CHECK ((id = 1))
);


--
-- Name: profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.profiles (
    id uuid NOT NULL,
    username text,
    display_name text,
    avatar_url text,
    bio text,
    wallet_address text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: push_campaigns; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.push_campaigns (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title text NOT NULL,
    body text NOT NULL,
    url text,
    audience text DEFAULT 'all'::text NOT NULL,
    sent_count integer DEFAULT 0 NOT NULL,
    failed_count integer DEFAULT 0 NOT NULL,
    status text DEFAULT 'draft'::text NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone
);


--
-- Name: push_devices; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.push_devices (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    wallet_address text,
    token text NOT NULL,
    platform text NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    last_seen_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT push_devices_platform_check CHECK ((platform = ANY (ARRAY['ios'::text, 'android'::text, 'web'::text])))
);


--
-- Name: qr_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.qr_codes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    token text NOT NULL,
    label text NOT NULL,
    pop_reward integer NOT NULL,
    event_id uuid,
    lat double precision,
    lng double precision,
    radius_m integer,
    expires_at timestamp with time zone NOT NULL,
    single_use boolean DEFAULT false NOT NULL,
    use_count integer DEFAULT 0 NOT NULL,
    active boolean DEFAULT true NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL,
    CONSTRAINT qr_codes_geofence_pair CHECK ((((lat IS NULL) AND (lng IS NULL)) OR ((lat IS NOT NULL) AND (lng IS NOT NULL) AND (radius_m IS NOT NULL)))),
    CONSTRAINT qr_codes_pop_reward_check CHECK (((pop_reward > 0) AND (pop_reward <= 1000000))),
    CONSTRAINT qr_codes_radius_m_check CHECK (((radius_m IS NULL) OR ((radius_m >= 10) AND (radius_m <= 50000))))
);


--
-- Name: qr_redemptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.qr_redemptions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code_id uuid NOT NULL,
    user_id uuid NOT NULL,
    pop_amount integer NOT NULL,
    tx_hash text,
    status text NOT NULL,
    lat double precision,
    lng double precision,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: referrals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.referrals (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    referrer_id uuid NOT NULL,
    referee_id uuid NOT NULL,
    event_id uuid NOT NULL,
    reward numeric DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT referrals_check CHECK ((referrer_id <> referee_id))
);


--
-- Name: reward_ledger; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reward_ledger (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    program_id uuid NOT NULL,
    kind text NOT NULL,
    market_slug text,
    wallet_address text NOT NULL,
    amount numeric NOT NULL,
    reason text NOT NULL,
    invoice_id text NOT NULL,
    txid text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT reward_ledger_kind_check CHECK ((kind = ANY (ARRAY['store'::text, 'community'::text]))),
    CONSTRAINT reward_ledger_reason_check CHECK ((reason = ANY (ARRAY['earn'::text, 'redeem'::text])))
);


--
-- Name: reward_programs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reward_programs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    nectar_store_id text NOT NULL,
    store_name text NOT NULL,
    logo_url text,
    market_slug text,
    rate_bps integer DEFAULT 100 NOT NULL,
    issue_type text DEFAULT 'store'::text NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    community_status text DEFAULT 'none'::text NOT NULL,
    community_credit_limit numeric DEFAULT 0 NOT NULL,
    community_balance numeric DEFAULT 0 NOT NULL,
    omni_property_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT reward_programs_community_credit_limit_check CHECK ((community_credit_limit >= (0)::numeric)),
    CONSTRAINT reward_programs_community_status_check CHECK ((community_status = ANY (ARRAY['none'::text, 'pending'::text, 'approved'::text, 'declined'::text, 'paused'::text]))),
    CONSTRAINT reward_programs_issue_type_check CHECK ((issue_type = ANY (ARRAY['store'::text, 'community'::text]))),
    CONSTRAINT reward_programs_rate_bps_check CHECK (((rate_bps >= 0) AND (rate_bps <= 2000)))
);


--
-- Name: reward_rules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reward_rules (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    action_key text NOT NULL,
    label text NOT NULL,
    description text,
    pop_amount numeric NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    org_id uuid DEFAULT '4774aa4d-ccd8-42eb-aa06-db50dfcbe6eb'::uuid NOT NULL,
    CONSTRAINT reward_rules_pop_amount_check CHECK ((pop_amount >= (0)::numeric))
);


--
-- Name: starter_txc_grants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.starter_txc_grants (
    address text NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    day date NOT NULL,
    amount_sats bigint NOT NULL,
    txid text,
    raw_tx text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT starter_txc_grants_amount_sats_check CHECK ((amount_sats > 0)),
    CONSTRAINT starter_txc_grants_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'sent'::text, 'failed'::text])))
);


--
-- Name: starter_txc_lock; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.starter_txc_lock (
    id boolean DEFAULT true NOT NULL,
    holder text,
    expires_at timestamp with time zone,
    CONSTRAINT starter_txc_lock_id_check CHECK (id)
);


--
-- Name: stripe_onramp_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stripe_onramp_events (
    event_id text NOT NULL,
    session_id text NOT NULL,
    event_created bigint NOT NULL,
    received_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: stripe_onramp_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stripe_onramp_sessions (
    reference uuid NOT NULL,
    owner_address text NOT NULL,
    deposit_address text NOT NULL,
    session_id text,
    status text DEFAULT 'creating'::text NOT NULL,
    livemode boolean,
    source_amount text,
    source_currency text,
    destination_amount text,
    destination_currency text NOT NULL,
    destination_network text NOT NULL,
    transaction_id text,
    stripe_created_at bigint,
    last_event_created bigint DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT stripe_onramp_deposit_valid CHECK ((deposit_address ~ '^0x[0-9a-fA-F]{40}$'::text)),
    CONSTRAINT stripe_onramp_destination_valid CHECK (((destination_currency = 'usdc'::text) AND (destination_network = ANY (ARRAY['base'::text, 'ethereum'::text])))),
    CONSTRAINT stripe_onramp_owner_valid CHECK ((owner_address ~ '^T[1-9A-HJ-NP-Za-km-z]{25,40}$'::text)),
    CONSTRAINT stripe_onramp_status_valid CHECK ((status = ANY (ARRAY['creating'::text, 'creation_failed'::text, 'initialized'::text, 'rejected'::text, 'requires_payment'::text, 'fulfillment_processing'::text, 'fulfillment_complete'::text, 'error'::text, 'needs_review'::text])))
);


--
-- Name: suppressed_emails; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.suppressed_emails (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email text NOT NULL,
    reason text NOT NULL,
    metadata jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT suppressed_emails_reason_check CHECK ((reason = ANY (ARRAY['unsubscribe'::text, 'bounce'::text, 'complaint'::text])))
);


--
-- Name: trivia_bank; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trivia_bank (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    category text NOT NULL,
    difficulty integer DEFAULT 2 NOT NULL,
    q text NOT NULL,
    options jsonb NOT NULL,
    answer integer NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    source text DEFAULT 'ai'::text NOT NULL,
    used_on date,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: usdc_receiving_addresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.usdc_receiving_addresses (
    owner_address text NOT NULL,
    deposit_address text NOT NULL,
    rails text[] NOT NULL,
    min_usd double precision NOT NULL,
    max_usd double precision NOT NULL,
    fee_bps integer NOT NULL,
    enabled boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    checked_at timestamp with time zone,
    check_failed_at timestamp with time zone
);


--
-- Name: usdc_registration_slots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.usdc_registration_slots (
    day date NOT NULL,
    owner_address text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: usdc_tsd_attempts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.usdc_tsd_attempts (
    owner_address text NOT NULL,
    started_at timestamp with time zone DEFAULT now() NOT NULL,
    registered boolean DEFAULT false NOT NULL
);


--
-- Name: user_roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_roles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    role public.app_role NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: wallet_backups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.wallet_backups (
    user_id uuid NOT NULL,
    wallet_address text NOT NULL,
    ciphertext text NOT NULL,
    iv text NOT NULL,
    salt text NOT NULL,
    version smallint DEFAULT 1 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: wallet_vault_backups; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.wallet_vault_backups (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    blob jsonb NOT NULL,
    origin text DEFAULT 'generated'::text NOT NULL,
    device_label text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: app_releases app_releases_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_releases
    ADD CONSTRAINT app_releases_pkey PRIMARY KEY (id);


--
-- Name: app_releases app_releases_platform_version_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.app_releases
    ADD CONSTRAINT app_releases_platform_version_key UNIQUE (platform, version);


--
-- Name: blast_campaigns blast_campaigns_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_campaigns
    ADD CONSTRAINT blast_campaigns_pkey PRIMARY KEY (campaign_id);


--
-- Name: blast_recipients blast_recipients_campaign_id_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_recipients
    ADD CONSTRAINT blast_recipients_campaign_id_email_key UNIQUE (campaign_id, email);


--
-- Name: blast_recipients blast_recipients_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_recipients
    ADD CONSTRAINT blast_recipients_pkey PRIMARY KEY (id);


--
-- Name: bridge_customers bridge_customers_customer_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bridge_customers
    ADD CONSTRAINT bridge_customers_customer_id_key UNIQUE (customer_id);


--
-- Name: bridge_customers bridge_customers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bridge_customers
    ADD CONSTRAINT bridge_customers_pkey PRIMARY KEY (owner_address);


--
-- Name: bridge_pilot_wallets bridge_pilot_wallets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bridge_pilot_wallets
    ADD CONSTRAINT bridge_pilot_wallets_pkey PRIMARY KEY (owner_address);


--
-- Name: bridge_used_envelopes bridge_used_envelopes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bridge_used_envelopes
    ADD CONSTRAINT bridge_used_envelopes_pkey PRIMARY KEY (sig);


--
-- Name: checkin_adjustments checkin_adjustments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_adjustments
    ADD CONSTRAINT checkin_adjustments_pkey PRIMARY KEY (id);


--
-- Name: checkin_award_entitlements checkin_award_entitlements_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_award_entitlements
    ADD CONSTRAINT checkin_award_entitlements_pkey PRIMARY KEY (id);


--
-- Name: checkin_award_entitlements checkin_award_entitlements_source_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_award_entitlements
    ADD CONSTRAINT checkin_award_entitlements_source_id_key UNIQUE (source_id);


--
-- Name: claims claims_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_pkey PRIMARY KEY (id);


--
-- Name: claims claims_user_id_event_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_user_id_event_id_key UNIQUE (user_id, event_id);


--
-- Name: email_send_log email_send_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_send_log
    ADD CONSTRAINT email_send_log_pkey PRIMARY KEY (id);


--
-- Name: email_send_state email_send_state_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_send_state
    ADD CONSTRAINT email_send_state_pkey PRIMARY KEY (id);


--
-- Name: email_templates email_templates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_templates
    ADD CONSTRAINT email_templates_pkey PRIMARY KEY (id);


--
-- Name: email_unsubscribe_tokens email_unsubscribe_tokens_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_unsubscribe_tokens
    ADD CONSTRAINT email_unsubscribe_tokens_email_key UNIQUE (email);


--
-- Name: email_unsubscribe_tokens email_unsubscribe_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_unsubscribe_tokens
    ADD CONSTRAINT email_unsubscribe_tokens_pkey PRIMARY KEY (id);


--
-- Name: email_unsubscribe_tokens email_unsubscribe_tokens_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_unsubscribe_tokens
    ADD CONSTRAINT email_unsubscribe_tokens_token_key UNIQUE (token);


--
-- Name: email_wallets email_wallets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_wallets
    ADD CONSTRAINT email_wallets_pkey PRIMARY KEY (email);


--
-- Name: email_wallets email_wallets_wallet_address_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_wallets
    ADD CONSTRAINT email_wallets_wallet_address_key UNIQUE (wallet_address);


--
-- Name: event_quiz_questions event_quiz_questions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_quiz_questions
    ADD CONSTRAINT event_quiz_questions_pkey PRIMARY KEY (id);


--
-- Name: event_rsvps event_rsvps_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_rsvps
    ADD CONSTRAINT event_rsvps_pkey PRIMARY KEY (id);


--
-- Name: event_signups event_signups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_signups
    ADD CONSTRAINT event_signups_pkey PRIMARY KEY (id);


--
-- Name: events events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_pkey PRIMARY KEY (id);


--
-- Name: game_plays game_plays_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game_plays
    ADD CONSTRAINT game_plays_pkey PRIMARY KEY (id);


--
-- Name: game_plays game_plays_user_id_game_key_puzzle_date_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game_plays
    ADD CONSTRAINT game_plays_user_id_game_key_puzzle_date_key UNIQUE (user_id, game_key, puzzle_date);


--
-- Name: game_puzzles game_puzzles_game_key_puzzle_date_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game_puzzles
    ADD CONSTRAINT game_puzzles_game_key_puzzle_date_key UNIQUE (game_key, puzzle_date);


--
-- Name: game_puzzles game_puzzles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game_puzzles
    ADD CONSTRAINT game_puzzles_pkey PRIMARY KEY (id);


--
-- Name: games games_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.games
    ADD CONSTRAINT games_pkey PRIMARY KEY (key);


--
-- Name: give_recipients give_recipients_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.give_recipients
    ADD CONSTRAINT give_recipients_pkey PRIMARY KEY (owner_address);


--
-- Name: hme_member_identities hme_member_identities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hme_member_identities
    ADD CONSTRAINT hme_member_identities_pkey PRIMARY KEY (member_id);


--
-- Name: hme_member_identities hme_member_identities_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hme_member_identities
    ADD CONSTRAINT hme_member_identities_user_id_key UNIQUE (user_id);


--
-- Name: hme_sso_nonces hme_sso_nonces_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.hme_sso_nonces
    ADD CONSTRAINT hme_sso_nonces_pkey PRIMARY KEY (nonce);


--
-- Name: market_news market_news_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_news
    ADD CONSTRAINT market_news_pkey PRIMARY KEY (id);


--
-- Name: market_requests market_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_requests
    ADD CONSTRAINT market_requests_pkey PRIMARY KEY (id);


--
-- Name: merchants merchants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.merchants
    ADD CONSTRAINT merchants_pkey PRIMARY KEY (id);


--
-- Name: nectarpay_stores nectarpay_stores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nectarpay_stores
    ADD CONSTRAINT nectarpay_stores_pkey PRIMARY KEY (id);


--
-- Name: nectarpay_sync_state nectarpay_sync_state_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nectarpay_sync_state
    ADD CONSTRAINT nectarpay_sync_state_pkey PRIMARY KEY (id);


--
-- Name: nfc_card_keys nfc_card_keys_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_card_keys
    ADD CONSTRAINT nfc_card_keys_pkey PRIMARY KEY (card_id);


--
-- Name: nfc_card_payments nfc_card_payments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_card_payments
    ADD CONSTRAINT nfc_card_payments_pkey PRIMARY KEY (id);


--
-- Name: nfc_cards nfc_cards_owner_address_pocket_index_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_cards
    ADD CONSTRAINT nfc_cards_owner_address_pocket_index_key UNIQUE (owner_address, pocket_index);


--
-- Name: nfc_cards nfc_cards_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_cards
    ADD CONSTRAINT nfc_cards_pkey PRIMARY KEY (id);


--
-- Name: nfc_cards nfc_cards_uid_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_cards
    ADD CONSTRAINT nfc_cards_uid_hash_key UNIQUE (uid_hash);


--
-- Name: nfc_wallet_telegram nfc_wallet_telegram_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_wallet_telegram
    ADD CONSTRAINT nfc_wallet_telegram_pkey PRIMARY KEY (owner_address);


--
-- Name: onramp_orders onramp_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.onramp_orders
    ADD CONSTRAINT onramp_orders_pkey PRIMARY KEY (id);


--
-- Name: organization_members organization_members_org_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_org_id_user_id_key UNIQUE (org_id, user_id);


--
-- Name: organization_members organization_members_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_pkey PRIMARY KEY (id);


--
-- Name: organization_wallet_secrets organization_wallet_secrets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_wallet_secrets
    ADD CONSTRAINT organization_wallet_secrets_pkey PRIMARY KEY (org_id);


--
-- Name: organizations organizations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_pkey PRIMARY KEY (id);


--
-- Name: organizations organizations_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_slug_key UNIQUE (slug);


--
-- Name: pop_awards pop_awards_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_awards
    ADD CONSTRAINT pop_awards_pkey PRIMARY KEY (id);


--
-- Name: pop_awards pop_awards_source_source_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_awards
    ADD CONSTRAINT pop_awards_source_source_id_key UNIQUE (source, source_id);


--
-- Name: pop_balance_mirror pop_balance_mirror_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_balance_mirror
    ADD CONSTRAINT pop_balance_mirror_pkey PRIMARY KEY (user_id);


--
-- Name: pop_claims pop_claims_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_claims
    ADD CONSTRAINT pop_claims_pkey PRIMARY KEY (txid);


--
-- Name: pop_markets pop_markets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_markets
    ADD CONSTRAINT pop_markets_pkey PRIMARY KEY (id);


--
-- Name: pop_markets pop_markets_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_markets
    ADD CONSTRAINT pop_markets_slug_key UNIQUE (slug);


--
-- Name: pop_mint_lock pop_mint_lock_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_mint_lock
    ADD CONSTRAINT pop_mint_lock_pkey PRIMARY KEY (id);


--
-- Name: profiles profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_pkey PRIMARY KEY (id);


--
-- Name: profiles profiles_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_username_key UNIQUE (username);


--
-- Name: push_campaigns push_campaigns_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_campaigns
    ADD CONSTRAINT push_campaigns_pkey PRIMARY KEY (id);


--
-- Name: push_devices push_devices_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_devices
    ADD CONSTRAINT push_devices_pkey PRIMARY KEY (id);


--
-- Name: push_devices push_devices_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_devices
    ADD CONSTRAINT push_devices_token_key UNIQUE (token);


--
-- Name: qr_codes qr_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_codes
    ADD CONSTRAINT qr_codes_pkey PRIMARY KEY (id);


--
-- Name: qr_codes qr_codes_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_codes
    ADD CONSTRAINT qr_codes_token_key UNIQUE (token);


--
-- Name: qr_redemptions qr_redemptions_code_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_redemptions
    ADD CONSTRAINT qr_redemptions_code_id_user_id_key UNIQUE (code_id, user_id);


--
-- Name: qr_redemptions qr_redemptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_redemptions
    ADD CONSTRAINT qr_redemptions_pkey PRIMARY KEY (id);


--
-- Name: referrals referrals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.referrals
    ADD CONSTRAINT referrals_pkey PRIMARY KEY (id);


--
-- Name: referrals referrals_referrer_id_referee_id_event_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.referrals
    ADD CONSTRAINT referrals_referrer_id_referee_id_event_id_key UNIQUE (referrer_id, referee_id, event_id);


--
-- Name: reward_ledger reward_ledger_invoice_id_reason_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_ledger
    ADD CONSTRAINT reward_ledger_invoice_id_reason_key UNIQUE (invoice_id, reason);


--
-- Name: reward_ledger reward_ledger_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_ledger
    ADD CONSTRAINT reward_ledger_pkey PRIMARY KEY (id);


--
-- Name: reward_programs reward_programs_nectar_store_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_programs
    ADD CONSTRAINT reward_programs_nectar_store_id_key UNIQUE (nectar_store_id);


--
-- Name: reward_programs reward_programs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_programs
    ADD CONSTRAINT reward_programs_pkey PRIMARY KEY (id);


--
-- Name: reward_rules reward_rules_action_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_rules
    ADD CONSTRAINT reward_rules_action_key_key UNIQUE (action_key);


--
-- Name: reward_rules reward_rules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_rules
    ADD CONSTRAINT reward_rules_pkey PRIMARY KEY (id);


--
-- Name: starter_txc_grants starter_txc_grants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.starter_txc_grants
    ADD CONSTRAINT starter_txc_grants_pkey PRIMARY KEY (address);


--
-- Name: starter_txc_lock starter_txc_lock_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.starter_txc_lock
    ADD CONSTRAINT starter_txc_lock_pkey PRIMARY KEY (id);


--
-- Name: stripe_onramp_events stripe_onramp_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stripe_onramp_events
    ADD CONSTRAINT stripe_onramp_events_pkey PRIMARY KEY (event_id);


--
-- Name: stripe_onramp_sessions stripe_onramp_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stripe_onramp_sessions
    ADD CONSTRAINT stripe_onramp_sessions_pkey PRIMARY KEY (reference);


--
-- Name: stripe_onramp_sessions stripe_onramp_sessions_session_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stripe_onramp_sessions
    ADD CONSTRAINT stripe_onramp_sessions_session_id_key UNIQUE (session_id);


--
-- Name: suppressed_emails suppressed_emails_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suppressed_emails
    ADD CONSTRAINT suppressed_emails_email_key UNIQUE (email);


--
-- Name: suppressed_emails suppressed_emails_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suppressed_emails
    ADD CONSTRAINT suppressed_emails_pkey PRIMARY KEY (id);


--
-- Name: trivia_bank trivia_bank_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trivia_bank
    ADD CONSTRAINT trivia_bank_pkey PRIMARY KEY (id);


--
-- Name: trivia_bank trivia_bank_q_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trivia_bank
    ADD CONSTRAINT trivia_bank_q_key UNIQUE (q);


--
-- Name: usdc_receiving_addresses usdc_receiving_addresses_deposit_address_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usdc_receiving_addresses
    ADD CONSTRAINT usdc_receiving_addresses_deposit_address_key UNIQUE (deposit_address);


--
-- Name: usdc_receiving_addresses usdc_receiving_addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usdc_receiving_addresses
    ADD CONSTRAINT usdc_receiving_addresses_pkey PRIMARY KEY (owner_address);


--
-- Name: usdc_registration_slots usdc_registration_slots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usdc_registration_slots
    ADD CONSTRAINT usdc_registration_slots_pkey PRIMARY KEY (day, owner_address);


--
-- Name: usdc_tsd_attempts usdc_tsd_attempts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.usdc_tsd_attempts
    ADD CONSTRAINT usdc_tsd_attempts_pkey PRIMARY KEY (owner_address);


--
-- Name: user_roles user_roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_roles
    ADD CONSTRAINT user_roles_pkey PRIMARY KEY (id);


--
-- Name: user_roles user_roles_user_id_role_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_roles
    ADD CONSTRAINT user_roles_user_id_role_key UNIQUE (user_id, role);


--
-- Name: wallet_backups wallet_backups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.wallet_backups
    ADD CONSTRAINT wallet_backups_pkey PRIMARY KEY (user_id);


--
-- Name: wallet_vault_backups wallet_vault_backups_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.wallet_vault_backups
    ADD CONSTRAINT wallet_vault_backups_pkey PRIMARY KEY (id);


--
-- Name: wallet_vault_backups wallet_vault_backups_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.wallet_vault_backups
    ADD CONSTRAINT wallet_vault_backups_user_id_key UNIQUE (user_id);


--
-- Name: app_releases_platform_released_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX app_releases_platform_released_at_idx ON public.app_releases USING btree (platform, released_at DESC);


--
-- Name: blast_campaigns_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX blast_campaigns_org_idx ON public.blast_campaigns USING btree (org_id);


--
-- Name: blast_recipients_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX blast_recipients_org_idx ON public.blast_recipients USING btree (org_id);


--
-- Name: bridge_customers_receiving_destination_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX bridge_customers_receiving_destination_key ON public.bridge_customers USING btree (receiving_destination) WHERE (receiving_destination IS NOT NULL);


--
-- Name: bridge_used_envelopes_used_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX bridge_used_envelopes_used_at_idx ON public.bridge_used_envelopes USING btree (used_at);


--
-- Name: claims_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claims_org_idx ON public.claims USING btree (org_id);


--
-- Name: event_quiz_questions_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX event_quiz_questions_org_idx ON public.event_quiz_questions USING btree (org_id);


--
-- Name: event_signups_email_unique_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX event_signups_email_unique_idx ON public.event_signups USING btree (lower(email));


--
-- Name: event_signups_event_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX event_signups_event_id_idx ON public.event_signups USING btree (event_id);


--
-- Name: event_signups_full_name_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX event_signups_full_name_idx ON public.event_signups USING btree (lower(full_name));


--
-- Name: event_signups_mobile_unique_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX event_signups_mobile_unique_idx ON public.event_signups USING btree (mobile_number);


--
-- Name: event_signups_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX event_signups_org_idx ON public.event_signups USING btree (org_id);


--
-- Name: events_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX events_org_idx ON public.events USING btree (org_id);


--
-- Name: events_slug_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX events_slug_key ON public.events USING btree (slug) WHERE (slug IS NOT NULL);


--
-- Name: events_visibility_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX events_visibility_idx ON public.events USING btree (visibility);


--
-- Name: game_plays_week_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX game_plays_week_idx ON public.game_plays USING btree (puzzle_date) WHERE finished;


--
-- Name: hme_sso_nonce_expiry_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX hme_sso_nonce_expiry_idx ON public.hme_sso_nonces USING btree (created_at);


--
-- Name: idx_blast_recipients_campaign; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_blast_recipients_campaign ON public.blast_recipients USING btree (campaign_id);


--
-- Name: idx_blast_recipients_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_blast_recipients_status ON public.blast_recipients USING btree (status) WHERE (status = ANY (ARRAY['pending'::text, 'sending'::text]));


--
-- Name: idx_email_send_log_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_send_log_created ON public.email_send_log USING btree (created_at DESC);


--
-- Name: idx_email_send_log_message; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_send_log_message ON public.email_send_log USING btree (message_id);


--
-- Name: idx_email_send_log_message_sent_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_email_send_log_message_sent_unique ON public.email_send_log USING btree (message_id) WHERE (status = 'sent'::text);


--
-- Name: idx_email_send_log_recipient; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_send_log_recipient ON public.email_send_log USING btree (recipient_email);


--
-- Name: idx_event_rsvps_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_rsvps_created_at ON public.event_rsvps USING btree (created_at DESC);


--
-- Name: idx_event_rsvps_event_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_rsvps_event_slug ON public.event_rsvps USING btree (event_slug);


--
-- Name: idx_event_signups_email; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_event_signups_email ON public.event_signups USING btree (email);


--
-- Name: idx_pop_awards_email; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_pop_awards_email ON public.pop_awards USING btree (email);


--
-- Name: idx_pop_awards_wallet; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_pop_awards_wallet ON public.pop_awards USING btree (wallet_address);


--
-- Name: idx_suppressed_emails_email; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_suppressed_emails_email ON public.suppressed_emails USING btree (email);


--
-- Name: idx_unsubscribe_tokens_token; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_unsubscribe_tokens_token ON public.email_unsubscribe_tokens USING btree (token);


--
-- Name: nectarpay_stores_active_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX nectarpay_stores_active_idx ON public.nectarpay_stores USING btree (is_active, listing);


--
-- Name: nectarpay_stores_needs_pin_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX nectarpay_stores_needs_pin_idx ON public.nectarpay_stores USING btree (is_active, city) WHERE (lat IS NULL);


--
-- Name: nfc_card_payments_card_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX nfc_card_payments_card_time ON public.nfc_card_payments USING btree (card_id, created_at DESC);


--
-- Name: nfc_card_payments_one_live_per_invoice; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX nfc_card_payments_one_live_per_invoice ON public.nfc_card_payments USING btree (invoice_id) WHERE (status = ANY (ARRAY['approval_required'::text, 'sending'::text, 'sent'::text]));


--
-- Name: nfc_cards_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX nfc_cards_owner ON public.nfc_cards USING btree (owner_address);


--
-- Name: onramp_orders_wallet_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX onramp_orders_wallet_idx ON public.onramp_orders USING btree (wallet_address, created_at DESC);


--
-- Name: organization_members_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX organization_members_org_idx ON public.organization_members USING btree (org_id);


--
-- Name: organization_members_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX organization_members_user_idx ON public.organization_members USING btree (user_id);


--
-- Name: pop_awards_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pop_awards_org_idx ON public.pop_awards USING btree (org_id);


--
-- Name: pop_claims_due; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX pop_claims_due ON public.pop_claims USING btree (status, next_try_at);


--
-- Name: pop_markets_short_slug_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX pop_markets_short_slug_key ON public.pop_markets USING btree (short_slug) WHERE (short_slug IS NOT NULL);


--
-- Name: push_devices_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX push_devices_user_idx ON public.push_devices USING btree (user_id);


--
-- Name: push_devices_wallet_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX push_devices_wallet_idx ON public.push_devices USING btree (wallet_address);


--
-- Name: qr_codes_active_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX qr_codes_active_idx ON public.qr_codes USING btree (active, expires_at);


--
-- Name: qr_codes_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX qr_codes_org_idx ON public.qr_codes USING btree (org_id);


--
-- Name: qr_codes_token_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX qr_codes_token_idx ON public.qr_codes USING btree (token);


--
-- Name: qr_redemptions_code_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX qr_redemptions_code_idx ON public.qr_redemptions USING btree (code_id);


--
-- Name: qr_redemptions_user_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX qr_redemptions_user_idx ON public.qr_redemptions USING btree (user_id);


--
-- Name: reward_ledger_wallet_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX reward_ledger_wallet_idx ON public.reward_ledger USING btree (wallet_address);


--
-- Name: reward_rules_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX reward_rules_org_idx ON public.reward_rules USING btree (org_id);


--
-- Name: starter_txc_grants_day_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX starter_txc_grants_day_idx ON public.starter_txc_grants USING btree (day);


--
-- Name: starter_txc_grants_updated_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX starter_txc_grants_updated_at_idx ON public.starter_txc_grants USING btree (updated_at);


--
-- Name: stripe_onramp_events_session_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX stripe_onramp_events_session_idx ON public.stripe_onramp_events USING btree (session_id);


--
-- Name: stripe_onramp_sessions_owner_created_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX stripe_onramp_sessions_owner_created_idx ON public.stripe_onramp_sessions USING btree (owner_address, created_at DESC);


--
-- Name: usdc_registration_slots_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX usdc_registration_slots_created_at_idx ON public.usdc_registration_slots USING btree (created_at);


--
-- Name: usdc_tsd_attempts_started_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX usdc_tsd_attempts_started_at_idx ON public.usdc_tsd_attempts USING btree (started_at);


--
-- Name: blast_recipients blast_recipients_set_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER blast_recipients_set_updated_at BEFORE UPDATE ON public.blast_recipients FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: event_signups checkin_durable_entitlement; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER checkin_durable_entitlement AFTER UPDATE ON public.event_signups FOR EACH ROW EXECUTE FUNCTION public.record_checkin_entitlement();


--
-- Name: event_signups checkin_guest_ceiling; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER checkin_guest_ceiling BEFORE UPDATE ON public.event_signups FOR EACH ROW EXECUTE FUNCTION public.audit_checkin_guests();


--
-- Name: email_templates email_templates_set_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER email_templates_set_updated_at BEFORE UPDATE ON public.email_templates FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: event_signups event_signups_apply_defaults_trigger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER event_signups_apply_defaults_trigger BEFORE INSERT ON public.event_signups FOR EACH ROW EXECUTE FUNCTION public.event_signups_apply_defaults();


--
-- Name: event_signups event_signups_defaults; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER event_signups_defaults BEFORE INSERT ON public.event_signups FOR EACH ROW EXECUTE FUNCTION public.event_signups_apply_defaults();


--
-- Name: event_signups event_signups_set_updated_at_trigger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER event_signups_set_updated_at_trigger BEFORE UPDATE ON public.event_signups FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: events events_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER events_updated_at BEFORE UPDATE ON public.events FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: market_news market_news_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER market_news_updated_at BEFORE UPDATE ON public.market_news FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: nfc_card_payments nfc_card_payments_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER nfc_card_payments_updated BEFORE UPDATE ON public.nfc_card_payments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: nfc_cards nfc_cards_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER nfc_cards_updated BEFORE UPDATE ON public.nfc_cards FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: nfc_wallet_telegram nfc_wallet_telegram_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER nfc_wallet_telegram_updated BEFORE UPDATE ON public.nfc_wallet_telegram FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: onramp_orders onramp_orders_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER onramp_orders_updated_at BEFORE UPDATE ON public.onramp_orders FOR EACH ROW EXECUTE FUNCTION public.touch_onramp_orders();


--
-- Name: organization_wallet_secrets organization_wallet_secrets_set_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER organization_wallet_secrets_set_updated_at BEFORE UPDATE ON public.organization_wallet_secrets FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: organizations organizations_set_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER organizations_set_updated_at BEFORE UPDATE ON public.organizations FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: profiles profiles_set_updated_at_trigger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER profiles_set_updated_at_trigger BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: qr_codes qr_codes_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER qr_codes_updated_at BEFORE UPDATE ON public.qr_codes FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: reward_ledger reward_ledger_atomic_balance; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reward_ledger_atomic_balance BEFORE INSERT ON public.reward_ledger FOR EACH ROW EXECUTE FUNCTION public.enforce_reward_ledger_balance();


--
-- Name: reward_ledger reward_ledger_immutable; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reward_ledger_immutable BEFORE DELETE OR UPDATE ON public.reward_ledger FOR EACH ROW EXECUTE FUNCTION public.reject_reward_ledger_mutation();


--
-- Name: reward_ledger reward_ledger_rollback_credit; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reward_ledger_rollback_credit AFTER DELETE ON public.reward_ledger FOR EACH ROW EXECUTE FUNCTION public.restore_reward_ledger_credit();


--
-- Name: reward_programs reward_programs_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reward_programs_updated BEFORE UPDATE ON public.reward_programs FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: reward_rules reward_rules_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reward_rules_updated_at BEFORE UPDATE ON public.reward_rules FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: pop_markets set_updated_at_markets; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER set_updated_at_markets BEFORE UPDATE ON public.pop_markets FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: merchants set_updated_at_merchants; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER set_updated_at_merchants BEFORE UPDATE ON public.merchants FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: usdc_receiving_addresses usdc_receiving_no_repoint; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER usdc_receiving_no_repoint BEFORE UPDATE ON public.usdc_receiving_addresses FOR EACH ROW EXECUTE FUNCTION public.prevent_usdc_receiving_repoint();


--
-- Name: wallet_backups wallet_backups_set_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER wallet_backups_set_updated_at BEFORE UPDATE ON public.wallet_backups FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: wallet_vault_backups wallet_vault_backups_set_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER wallet_vault_backups_set_updated_at BEFORE UPDATE ON public.wallet_vault_backups FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: blast_campaigns blast_campaigns_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_campaigns
    ADD CONSTRAINT blast_campaigns_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: blast_campaigns blast_campaigns_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_campaigns
    ADD CONSTRAINT blast_campaigns_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: blast_recipients blast_recipients_campaign_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_recipients
    ADD CONSTRAINT blast_recipients_campaign_id_fkey FOREIGN KEY (campaign_id) REFERENCES public.blast_campaigns(campaign_id) ON DELETE CASCADE;


--
-- Name: blast_recipients blast_recipients_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.blast_recipients
    ADD CONSTRAINT blast_recipients_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: checkin_adjustments checkin_adjustments_signup_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_adjustments
    ADD CONSTRAINT checkin_adjustments_signup_id_fkey FOREIGN KEY (signup_id) REFERENCES public.event_signups(id);


--
-- Name: checkin_award_entitlements checkin_award_entitlements_signup_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.checkin_award_entitlements
    ADD CONSTRAINT checkin_award_entitlements_signup_id_fkey FOREIGN KEY (signup_id) REFERENCES public.event_signups(id);


--
-- Name: claims claims_event_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_event_id_fkey FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE CASCADE;


--
-- Name: claims claims_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: claims claims_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claims
    ADD CONSTRAINT claims_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: email_templates email_templates_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_templates
    ADD CONSTRAINT email_templates_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: event_quiz_questions event_quiz_questions_event_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_quiz_questions
    ADD CONSTRAINT event_quiz_questions_event_id_fkey FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE CASCADE;


--
-- Name: event_quiz_questions event_quiz_questions_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_quiz_questions
    ADD CONSTRAINT event_quiz_questions_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: event_signups event_signups_event_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_signups
    ADD CONSTRAINT event_signups_event_id_fkey FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE SET NULL;


--
-- Name: event_signups event_signups_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.event_signups
    ADD CONSTRAINT event_signups_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: events events_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);


--
-- Name: events events_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: game_plays game_plays_game_key_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game_plays
    ADD CONSTRAINT game_plays_game_key_fkey FOREIGN KEY (game_key) REFERENCES public.games(key) ON DELETE CASCADE;


--
-- Name: game_puzzles game_puzzles_game_key_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.game_puzzles
    ADD CONSTRAINT game_puzzles_game_key_fkey FOREIGN KEY (game_key) REFERENCES public.games(key) ON DELETE CASCADE;


--
-- Name: merchants merchants_market_slug_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.merchants
    ADD CONSTRAINT merchants_market_slug_fkey FOREIGN KEY (market_slug) REFERENCES public.pop_markets(slug) ON DELETE CASCADE;


--
-- Name: nfc_card_keys nfc_card_keys_card_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_card_keys
    ADD CONSTRAINT nfc_card_keys_card_id_fkey FOREIGN KEY (card_id) REFERENCES public.nfc_cards(id) ON DELETE CASCADE;


--
-- Name: nfc_card_payments nfc_card_payments_card_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.nfc_card_payments
    ADD CONSTRAINT nfc_card_payments_card_id_fkey FOREIGN KEY (card_id) REFERENCES public.nfc_cards(id);


--
-- Name: organization_members organization_members_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: organization_members organization_members_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: organization_wallet_secrets organization_wallet_secrets_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_wallet_secrets
    ADD CONSTRAINT organization_wallet_secrets_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: organizations organizations_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id);


--
-- Name: pop_awards pop_awards_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_awards
    ADD CONSTRAINT pop_awards_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: pop_balance_mirror pop_balance_mirror_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_balance_mirror
    ADD CONSTRAINT pop_balance_mirror_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: pop_markets pop_markets_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.pop_markets
    ADD CONSTRAINT pop_markets_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE SET NULL;


--
-- Name: profiles profiles_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.profiles
    ADD CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: push_campaigns push_campaigns_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_campaigns
    ADD CONSTRAINT push_campaigns_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: push_devices push_devices_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.push_devices
    ADD CONSTRAINT push_devices_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: qr_codes qr_codes_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_codes
    ADD CONSTRAINT qr_codes_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;


--
-- Name: qr_codes qr_codes_event_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_codes
    ADD CONSTRAINT qr_codes_event_id_fkey FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE SET NULL;


--
-- Name: qr_codes qr_codes_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_codes
    ADD CONSTRAINT qr_codes_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: qr_redemptions qr_redemptions_code_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_redemptions
    ADD CONSTRAINT qr_redemptions_code_id_fkey FOREIGN KEY (code_id) REFERENCES public.qr_codes(id) ON DELETE CASCADE;


--
-- Name: qr_redemptions qr_redemptions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.qr_redemptions
    ADD CONSTRAINT qr_redemptions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: referrals referrals_event_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.referrals
    ADD CONSTRAINT referrals_event_id_fkey FOREIGN KEY (event_id) REFERENCES public.events(id) ON DELETE CASCADE;


--
-- Name: referrals referrals_referee_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.referrals
    ADD CONSTRAINT referrals_referee_id_fkey FOREIGN KEY (referee_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: referrals referrals_referrer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.referrals
    ADD CONSTRAINT referrals_referrer_id_fkey FOREIGN KEY (referrer_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: reward_ledger reward_ledger_program_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_ledger
    ADD CONSTRAINT reward_ledger_program_id_fkey FOREIGN KEY (program_id) REFERENCES public.reward_programs(id);


--
-- Name: reward_rules reward_rules_org_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reward_rules
    ADD CONSTRAINT reward_rules_org_id_fkey FOREIGN KEY (org_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: user_roles user_roles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_roles
    ADD CONSTRAINT user_roles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: events Admins can manage events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins can manage events" ON public.events USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_rsvps Admins delete RSVPs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins delete RSVPs" ON public.event_rsvps FOR DELETE TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_signups Admins delete signups; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins delete signups" ON public.event_signups FOR DELETE TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: blast_campaigns Admins manage blast campaigns; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins manage blast campaigns" ON public.blast_campaigns TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: blast_recipients Admins manage blast recipients; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins manage blast recipients" ON public.blast_recipients TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: email_templates Admins manage email templates; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins manage email templates" ON public.email_templates TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: qr_codes Admins manage qr_codes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins manage qr_codes" ON public.qr_codes TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_quiz_questions Admins manage quiz; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins manage quiz" ON public.event_quiz_questions USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: reward_rules Admins manage reward rules; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins manage reward rules" ON public.reward_rules TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: checkin_award_entitlements Admins read award entitlements; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins read award entitlements" ON public.checkin_award_entitlements FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: checkin_adjustments Admins read checkin adjustments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins read checkin adjustments" ON public.checkin_adjustments FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: reward_ledger Admins read reward ledger; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins read reward ledger" ON public.reward_ledger FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: reward_programs Admins read reward programs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins read reward programs" ON public.reward_programs FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_rsvps Admins update RSVPs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins update RSVPs" ON public.event_rsvps FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: reward_programs Admins update reward programs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins update reward programs" ON public.reward_programs FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_signups Admins update signups; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins update signups" ON public.event_signups FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_rsvps Admins view all RSVPs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins view all RSVPs" ON public.event_rsvps FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: claims Admins view all claims; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins view all claims" ON public.claims FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: event_signups Admins view all signups; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admins view all signups" ON public.event_signups FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: organizations Anon can read featured orgs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anon can read featured orgs" ON public.organizations FOR SELECT TO anon USING (((is_featured = true) AND (status = 'active'::text)));


--
-- Name: events Anonymous users can view public events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anonymous users can view public events" ON public.events FOR SELECT TO anon USING ((visibility = 'public'::public.event_visibility));


--
-- Name: games Anyone can read games; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can read games" ON public.games FOR SELECT TO authenticated, anon USING (true);


--
-- Name: event_rsvps Anyone can submit an RSVP; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can submit an RSVP" ON public.event_rsvps FOR INSERT TO authenticated, anon WITH CHECK (((length(full_name) >= 1) AND (length(full_name) <= 120) AND ((length(email) >= 3) AND (length(email) <= 254)) AND (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'::text) AND ((length(contact_number) >= 3) AND (length(contact_number) <= 32)) AND ((notes IS NULL) OR (length(notes) <= 1000))));


--
-- Name: organization_members Members can read their org roster; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Members can read their org roster" ON public.organization_members FOR SELECT USING (public.is_org_member(auth.uid(), org_id));


--
-- Name: organizations Members can read their orgs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Members can read their orgs" ON public.organizations FOR SELECT USING ((public.is_org_member(auth.uid(), id) OR (is_featured = true)));


--
-- Name: reward_rules Members read own org enabled rules; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Members read own org enabled rules" ON public.reward_rules FOR SELECT TO authenticated USING (((enabled = true) AND public.is_org_member(auth.uid(), org_id)));


--
-- Name: wallet_backups No direct client access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "No direct client access" ON public.wallet_backups TO authenticated, anon USING (false) WITH CHECK (false);


--
-- Name: event_signups Org admins delete signups; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins delete signups" ON public.event_signups FOR DELETE USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: blast_campaigns Org admins manage blast campaigns; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins manage blast campaigns" ON public.blast_campaigns USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: blast_recipients Org admins manage blast recipients; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins manage blast recipients" ON public.blast_recipients USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: events Org admins manage events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins manage events" ON public.events USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: qr_codes Org admins manage qr_codes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins manage qr_codes" ON public.qr_codes USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: event_quiz_questions Org admins manage quiz; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins manage quiz" ON public.event_quiz_questions USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: reward_rules Org admins manage reward rules; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins manage reward rules" ON public.reward_rules USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role]));


--
-- Name: event_signups Org admins update signups; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins update signups" ON public.event_signups FOR UPDATE USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role, 'staff'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role, 'staff'::public.org_role]));


--
-- Name: claims Org admins view claims; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins view claims" ON public.claims FOR SELECT USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role, 'staff'::public.org_role]));


--
-- Name: pop_awards Org admins view pop_awards; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins view pop_awards" ON public.pop_awards FOR SELECT USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role, 'staff'::public.org_role]));


--
-- Name: event_signups Org admins view signups; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Org admins view signups" ON public.event_signups FOR SELECT USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role, 'admin'::public.org_role, 'staff'::public.org_role]));


--
-- Name: organization_members Owners can add members; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Owners can add members" ON public.organization_members FOR INSERT WITH CHECK (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role]));


--
-- Name: organization_members Owners can remove members; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Owners can remove members" ON public.organization_members FOR DELETE USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role]));


--
-- Name: organization_members Owners can update members; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Owners can update members" ON public.organization_members FOR UPDATE USING (public.has_org_role(auth.uid(), org_id, ARRAY['owner'::public.org_role]));


--
-- Name: organizations Owners can update their orgs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Owners can update their orgs" ON public.organizations FOR UPDATE USING (public.has_org_role(auth.uid(), id, ARRAY['owner'::public.org_role])) WITH CHECK (public.has_org_role(auth.uid(), id, ARRAY['owner'::public.org_role]));


--
-- Name: wallet_vault_backups Owners manage their own vault backup; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Owners manage their own vault backup" ON public.wallet_vault_backups TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));


--
-- Name: app_releases Release info is public; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Release info is public" ON public.app_releases FOR SELECT TO authenticated, anon USING (true);


--
-- Name: email_send_log Service role can insert send log; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can insert send log" ON public.email_send_log FOR INSERT WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: suppressed_emails Service role can insert suppressed emails; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can insert suppressed emails" ON public.suppressed_emails FOR INSERT WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: email_unsubscribe_tokens Service role can insert tokens; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can insert tokens" ON public.email_unsubscribe_tokens FOR INSERT WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: email_send_state Service role can manage send state; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can manage send state" ON public.email_send_state USING ((auth.role() = 'service_role'::text)) WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: email_unsubscribe_tokens Service role can mark tokens as used; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can mark tokens as used" ON public.email_unsubscribe_tokens FOR UPDATE USING ((auth.role() = 'service_role'::text)) WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: email_send_log Service role can read send log; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can read send log" ON public.email_send_log FOR SELECT USING ((auth.role() = 'service_role'::text));


--
-- Name: suppressed_emails Service role can read suppressed emails; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can read suppressed emails" ON public.suppressed_emails FOR SELECT USING ((auth.role() = 'service_role'::text));


--
-- Name: email_unsubscribe_tokens Service role can read tokens; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can read tokens" ON public.email_unsubscribe_tokens FOR SELECT USING ((auth.role() = 'service_role'::text));


--
-- Name: email_send_log Service role can update send log; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can update send log" ON public.email_send_log FOR UPDATE USING ((auth.role() = 'service_role'::text)) WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: events Signed-in users can view non-private events; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Signed-in users can view non-private events" ON public.events FOR SELECT TO authenticated USING (((visibility <> 'private'::public.event_visibility) OR public.is_org_member(auth.uid(), org_id)));


--
-- Name: profiles Users can insert own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT WITH CHECK ((auth.uid() = id));


--
-- Name: profiles Users can update own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE USING ((auth.uid() = id));


--
-- Name: profiles Users can view own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own profile" ON public.profiles FOR SELECT TO authenticated USING ((auth.uid() = id));


--
-- Name: user_roles Users can view own roles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own roles" ON public.user_roles FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: email_wallets Users can view their own email wallet; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own email wallet" ON public.email_wallets FOR SELECT TO authenticated USING ((claimed_by_user_id = auth.uid()));


--
-- Name: pop_balance_mirror Users view own balance; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users view own balance" ON public.pop_balance_mirror FOR SELECT TO authenticated USING ((auth.uid() = user_id));


--
-- Name: claims Users view own claims; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users view own claims" ON public.claims FOR SELECT TO authenticated USING ((auth.uid() = user_id));


--
-- Name: qr_redemptions Users view own redemptions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users view own redemptions" ON public.qr_redemptions FOR SELECT TO authenticated USING (((auth.uid() = user_id) OR public.has_role(auth.uid(), 'admin'::public.app_role)));


--
-- Name: referrals Users view own referrals; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users view own referrals" ON public.referrals FOR SELECT USING (((auth.uid() = referrer_id) OR (auth.uid() = referee_id)));


--
-- Name: pop_awards Users view their own POP awards; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users view their own POP awards" ON public.pop_awards FOR SELECT TO authenticated USING (public.user_owns_email(auth.uid(), email));


--
-- Name: push_campaigns admins manage campaigns; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "admins manage campaigns" ON public.push_campaigns TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: push_devices admins read devices; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "admins read devices" ON public.push_devices FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: market_requests admins read market requests; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "admins read market requests" ON public.market_requests FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: market_requests admins update market requests; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "admins update market requests" ON public.market_requests FOR UPDATE TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: market_requests anyone can request a market; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "anyone can request a market" ON public.market_requests FOR INSERT TO authenticated, anon WITH CHECK (((status = 'new'::text) AND ((length(btrim(city)) >= 1) AND (length(btrim(city)) <= 120)) AND ((length(btrim(name)) >= 1) AND (length(btrim(name)) <= 120)) AND ((length(btrim(email)) >= 3) AND (length(btrim(email)) <= 254)) AND (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'::text) AND ((region IS NULL) OR (length(region) <= 120)) AND ((country IS NULL) OR (length(country) <= 120)) AND ((why IS NULL) OR (length(why) <= 2000))));


--
-- Name: app_releases; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.app_releases ENABLE ROW LEVEL SECURITY;

--
-- Name: blast_campaigns; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.blast_campaigns ENABLE ROW LEVEL SECURITY;

--
-- Name: blast_recipients; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.blast_recipients ENABLE ROW LEVEL SECURITY;

--
-- Name: bridge_customers; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bridge_customers ENABLE ROW LEVEL SECURITY;

--
-- Name: bridge_pilot_wallets; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bridge_pilot_wallets ENABLE ROW LEVEL SECURITY;

--
-- Name: bridge_used_envelopes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bridge_used_envelopes ENABLE ROW LEVEL SECURITY;

--
-- Name: checkin_adjustments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.checkin_adjustments ENABLE ROW LEVEL SECURITY;

--
-- Name: checkin_award_entitlements; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.checkin_award_entitlements ENABLE ROW LEVEL SECURITY;

--
-- Name: claims; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claims ENABLE ROW LEVEL SECURITY;

--
-- Name: email_send_log; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_send_log ENABLE ROW LEVEL SECURITY;

--
-- Name: email_send_state; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_send_state ENABLE ROW LEVEL SECURITY;

--
-- Name: email_templates; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_templates ENABLE ROW LEVEL SECURITY;

--
-- Name: email_unsubscribe_tokens; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_unsubscribe_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: email_wallets; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_wallets ENABLE ROW LEVEL SECURITY;

--
-- Name: event_quiz_questions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.event_quiz_questions ENABLE ROW LEVEL SECURITY;

--
-- Name: event_rsvps; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.event_rsvps ENABLE ROW LEVEL SECURITY;

--
-- Name: event_signups; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.event_signups ENABLE ROW LEVEL SECURITY;

--
-- Name: events; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;

--
-- Name: game_plays; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.game_plays ENABLE ROW LEVEL SECURITY;

--
-- Name: game_puzzles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.game_puzzles ENABLE ROW LEVEL SECURITY;

--
-- Name: games; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.games ENABLE ROW LEVEL SECURITY;

--
-- Name: give_recipients; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.give_recipients ENABLE ROW LEVEL SECURITY;

--
-- Name: hme_member_identities; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.hme_member_identities ENABLE ROW LEVEL SECURITY;

--
-- Name: hme_sso_nonces; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.hme_sso_nonces ENABLE ROW LEVEL SECURITY;

--
-- Name: market_news; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.market_news ENABLE ROW LEVEL SECURITY;

--
-- Name: market_news market_news admin manage; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "market_news admin manage" ON public.market_news TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: market_news market_news public read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "market_news public read" ON public.market_news FOR SELECT TO authenticated, anon USING (true);


--
-- Name: market_requests; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.market_requests ENABLE ROW LEVEL SECURITY;

--
-- Name: pop_markets markets admin write; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "markets admin write" ON public.pop_markets TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: pop_markets markets readable by all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "markets readable by all" ON public.pop_markets FOR SELECT USING (true);


--
-- Name: merchants; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.merchants ENABLE ROW LEVEL SECURITY;

--
-- Name: merchants merchants admin write; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "merchants admin write" ON public.merchants TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role)) WITH CHECK (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: merchants merchants public read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "merchants public read" ON public.merchants FOR SELECT USING ((is_active = true));


--
-- Name: nectarpay_stores; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.nectarpay_stores ENABLE ROW LEVEL SECURITY;

--
-- Name: nectarpay_stores nectarpay_stores_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY nectarpay_stores_read ON public.nectarpay_stores FOR SELECT TO authenticated, anon USING (true);


--
-- Name: nectarpay_sync_state; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.nectarpay_sync_state ENABLE ROW LEVEL SECURITY;

--
-- Name: nectarpay_sync_state nectarpay_sync_state_admin_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY nectarpay_sync_state_admin_read ON public.nectarpay_sync_state FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: nfc_card_keys; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.nfc_card_keys ENABLE ROW LEVEL SECURITY;

--
-- Name: nfc_card_payments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.nfc_card_payments ENABLE ROW LEVEL SECURITY;

--
-- Name: nfc_cards; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.nfc_cards ENABLE ROW LEVEL SECURITY;

--
-- Name: nfc_wallet_telegram; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.nfc_wallet_telegram ENABLE ROW LEVEL SECURITY;

--
-- Name: onramp_orders; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.onramp_orders ENABLE ROW LEVEL SECURITY;

--
-- Name: onramp_orders onramp_orders_admin_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY onramp_orders_admin_read ON public.onramp_orders FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'admin'::public.app_role));


--
-- Name: organization_members; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.organization_members ENABLE ROW LEVEL SECURITY;

--
-- Name: organization_wallet_secrets; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.organization_wallet_secrets ENABLE ROW LEVEL SECURITY;

--
-- Name: organizations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;

--
-- Name: push_devices own devices; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "own devices" ON public.push_devices TO authenticated USING ((user_id = auth.uid())) WITH CHECK ((user_id = auth.uid()));


--
-- Name: pop_awards; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.pop_awards ENABLE ROW LEVEL SECURITY;

--
-- Name: pop_balance_mirror; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.pop_balance_mirror ENABLE ROW LEVEL SECURITY;

--
-- Name: pop_claims; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.pop_claims ENABLE ROW LEVEL SECURITY;

--
-- Name: pop_markets; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.pop_markets ENABLE ROW LEVEL SECURITY;

--
-- Name: pop_mint_lock; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.pop_mint_lock ENABLE ROW LEVEL SECURITY;

--
-- Name: profiles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

--
-- Name: push_campaigns; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.push_campaigns ENABLE ROW LEVEL SECURITY;

--
-- Name: push_devices; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.push_devices ENABLE ROW LEVEL SECURITY;

--
-- Name: qr_codes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.qr_codes ENABLE ROW LEVEL SECURITY;

--
-- Name: qr_redemptions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.qr_redemptions ENABLE ROW LEVEL SECURITY;

--
-- Name: referrals; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.referrals ENABLE ROW LEVEL SECURITY;

--
-- Name: reward_ledger; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.reward_ledger ENABLE ROW LEVEL SECURITY;

--
-- Name: reward_programs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.reward_programs ENABLE ROW LEVEL SECURITY;

--
-- Name: reward_rules; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.reward_rules ENABLE ROW LEVEL SECURITY;

--
-- Name: starter_txc_grants; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.starter_txc_grants ENABLE ROW LEVEL SECURITY;

--
-- Name: starter_txc_lock; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.starter_txc_lock ENABLE ROW LEVEL SECURITY;

--
-- Name: stripe_onramp_events; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.stripe_onramp_events ENABLE ROW LEVEL SECURITY;

--
-- Name: stripe_onramp_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.stripe_onramp_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: suppressed_emails; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.suppressed_emails ENABLE ROW LEVEL SECURITY;

--
-- Name: trivia_bank; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.trivia_bank ENABLE ROW LEVEL SECURITY;

--
-- Name: usdc_receiving_addresses; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.usdc_receiving_addresses ENABLE ROW LEVEL SECURITY;

--
-- Name: usdc_registration_slots; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.usdc_registration_slots ENABLE ROW LEVEL SECURITY;

--
-- Name: usdc_tsd_attempts; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.usdc_tsd_attempts ENABLE ROW LEVEL SECURITY;

--
-- Name: user_roles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

--
-- Name: wallet_backups; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.wallet_backups ENABLE ROW LEVEL SECURITY;

--
-- Name: wallet_vault_backups; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.wallet_vault_backups ENABLE ROW LEVEL SECURITY;

--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: -
--

GRANT USAGE ON SCHEMA public TO postgres;
GRANT USAGE ON SCHEMA public TO anon;
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT USAGE ON SCHEMA public TO service_role;
GRANT USAGE ON SCHEMA public TO sandbox_exec;


--
-- Name: FUNCTION acquire_pop_mint_lock(p_holder text, p_ttl_seconds integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.acquire_pop_mint_lock(p_holder text, p_ttl_seconds integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.acquire_pop_mint_lock(p_holder text, p_ttl_seconds integer) TO service_role;


--
-- Name: FUNCTION acquire_starter_txc_lock(p_holder text, p_ttl_seconds integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.acquire_starter_txc_lock(p_holder text, p_ttl_seconds integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.acquire_starter_txc_lock(p_holder text, p_ttl_seconds integer) TO service_role;


--
-- Name: FUNCTION audit_checkin_guests(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.audit_checkin_guests() FROM PUBLIC;
GRANT ALL ON FUNCTION public.audit_checkin_guests() TO service_role;


--
-- Name: FUNCTION claim_nectarpay_sync(p_minutes integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.claim_nectarpay_sync(p_minutes integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.claim_nectarpay_sync(p_minutes integer) TO service_role;


--
-- Name: TABLE pop_awards; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.pop_awards TO anon;
GRANT ALL ON TABLE public.pop_awards TO authenticated;
GRANT ALL ON TABLE public.pop_awards TO service_role;
GRANT SELECT,INSERT ON TABLE public.pop_awards TO sandbox_exec;


--
-- Name: FUNCTION claim_pop_award(p_award_id uuid); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.claim_pop_award(p_award_id uuid) FROM PUBLIC;
GRANT ALL ON FUNCTION public.claim_pop_award(p_award_id uuid) TO service_role;


--
-- Name: FUNCTION claim_starter_txc_grant(p_address text, p_amount bigint, p_daily integer, p_minute integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.claim_starter_txc_grant(p_address text, p_amount bigint, p_daily integer, p_minute integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.claim_starter_txc_grant(p_address text, p_amount bigint, p_daily integer, p_minute integer) TO service_role;


--
-- Name: FUNCTION claim_usdc_registration_slot(p_owner text, p_daily integer, p_minute integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.claim_usdc_registration_slot(p_owner text, p_daily integer, p_minute integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.claim_usdc_registration_slot(p_owner text, p_daily integer, p_minute integer) TO service_role;


--
-- Name: FUNCTION claim_usdc_tsd_attempt(p_owner text, p_step text, p_global integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.claim_usdc_tsd_attempt(p_owner text, p_step text, p_global integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.claim_usdc_tsd_attempt(p_owner text, p_step text, p_global integer) TO service_role;


--
-- Name: FUNCTION consume_qr_code(p_code_id uuid, p_user_id uuid, p_lat double precision, p_lng double precision); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.consume_qr_code(p_code_id uuid, p_user_id uuid, p_lat double precision, p_lng double precision) FROM PUBLIC;
GRANT ALL ON FUNCTION public.consume_qr_code(p_code_id uuid, p_user_id uuid, p_lat double precision, p_lng double precision) TO service_role;


--
-- Name: FUNCTION delete_email(queue_name text, message_id bigint); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.delete_email(queue_name text, message_id bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.delete_email(queue_name text, message_id bigint) TO service_role;


--
-- Name: FUNCTION email_queue_dispatch(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.email_queue_dispatch() FROM PUBLIC;
GRANT ALL ON FUNCTION public.email_queue_dispatch() TO service_role;


--
-- Name: FUNCTION email_queue_wake(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.email_queue_wake() FROM PUBLIC;
GRANT ALL ON FUNCTION public.email_queue_wake() TO service_role;


--
-- Name: FUNCTION enforce_reward_ledger_balance(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.enforce_reward_ledger_balance() FROM PUBLIC;
GRANT ALL ON FUNCTION public.enforce_reward_ledger_balance() TO service_role;


--
-- Name: FUNCTION enqueue_email(queue_name text, payload jsonb); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.enqueue_email(queue_name text, payload jsonb) FROM PUBLIC;
GRANT ALL ON FUNCTION public.enqueue_email(queue_name text, payload jsonb) TO service_role;


--
-- Name: FUNCTION event_signups_apply_defaults(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.event_signups_apply_defaults() FROM PUBLIC;
GRANT ALL ON FUNCTION public.event_signups_apply_defaults() TO service_role;


--
-- Name: FUNCTION handle_new_user(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC;
GRANT ALL ON FUNCTION public.handle_new_user() TO service_role;


--
-- Name: FUNCTION has_org_role(_user_id uuid, _org_id uuid, _roles public.org_role[]); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.has_org_role(_user_id uuid, _org_id uuid, _roles public.org_role[]) FROM PUBLIC;
GRANT ALL ON FUNCTION public.has_org_role(_user_id uuid, _org_id uuid, _roles public.org_role[]) TO authenticated;
GRANT ALL ON FUNCTION public.has_org_role(_user_id uuid, _org_id uuid, _roles public.org_role[]) TO service_role;


--
-- Name: FUNCTION has_role(_user_id uuid, _role public.app_role); Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON FUNCTION public.has_role(_user_id uuid, _role public.app_role) TO anon;
GRANT ALL ON FUNCTION public.has_role(_user_id uuid, _role public.app_role) TO authenticated;
GRANT ALL ON FUNCTION public.has_role(_user_id uuid, _role public.app_role) TO service_role;


--
-- Name: FUNCTION is_org_member(_user_id uuid, _org_id uuid); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.is_org_member(_user_id uuid, _org_id uuid) FROM PUBLIC;
GRANT ALL ON FUNCTION public.is_org_member(_user_id uuid, _org_id uuid) TO authenticated;
GRANT ALL ON FUNCTION public.is_org_member(_user_id uuid, _org_id uuid) TO service_role;


--
-- Name: FUNCTION move_to_dlq(source_queue text, dlq_name text, message_id bigint, payload jsonb); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.move_to_dlq(source_queue text, dlq_name text, message_id bigint, payload jsonb) FROM PUBLIC;
GRANT ALL ON FUNCTION public.move_to_dlq(source_queue text, dlq_name text, message_id bigint, payload jsonb) TO service_role;


--
-- Name: TABLE nfc_card_payments; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.nfc_card_payments TO anon;
GRANT ALL ON TABLE public.nfc_card_payments TO authenticated;
GRANT ALL ON TABLE public.nfc_card_payments TO service_role;
GRANT SELECT,INSERT ON TABLE public.nfc_card_payments TO sandbox_exec;


--
-- Name: FUNCTION nfc_claim_approval(p_payment uuid, p_chat text, p_approve boolean); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.nfc_claim_approval(p_payment uuid, p_chat text, p_approve boolean) FROM PUBLIC;
GRANT ALL ON FUNCTION public.nfc_claim_approval(p_payment uuid, p_chat text, p_approve boolean) TO service_role;


--
-- Name: FUNCTION nfc_record_pin(p_card uuid, p_ok boolean); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.nfc_record_pin(p_card uuid, p_ok boolean) FROM PUBLIC;
GRANT ALL ON FUNCTION public.nfc_record_pin(p_card uuid, p_ok boolean) TO service_role;


--
-- Name: FUNCTION nfc_reserve_payment(p_card uuid, p_invoice text, p_merchant text, p_usd numeric, p_tsd numeric, p_recipient text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.nfc_reserve_payment(p_card uuid, p_invoice text, p_merchant text, p_usd numeric, p_tsd numeric, p_recipient text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.nfc_reserve_payment(p_card uuid, p_invoice text, p_merchant text, p_usd numeric, p_tsd numeric, p_recipient text) TO service_role;


--
-- Name: FUNCTION pop_address_rank(_address text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.pop_address_rank(_address text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.pop_address_rank(_address text) TO service_role;


--
-- Name: FUNCTION prevent_usdc_receiving_repoint(); Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON FUNCTION public.prevent_usdc_receiving_repoint() TO anon;
GRANT ALL ON FUNCTION public.prevent_usdc_receiving_repoint() TO authenticated;
GRANT ALL ON FUNCTION public.prevent_usdc_receiving_repoint() TO service_role;


--
-- Name: FUNCTION read_email_batch(queue_name text, batch_size integer, vt integer); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.read_email_batch(queue_name text, batch_size integer, vt integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.read_email_batch(queue_name text, batch_size integer, vt integer) TO service_role;


--
-- Name: FUNCTION record_checkin_entitlement(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.record_checkin_entitlement() FROM PUBLIC;
GRANT ALL ON FUNCTION public.record_checkin_entitlement() TO service_role;


--
-- Name: FUNCTION record_stripe_onramp_event(p_event_id text, p_event_created bigint, p_reference text, p_session_id text, p_status text, p_livemode boolean, p_wallet_address text, p_source_amount text, p_source_currency text, p_destination_amount text, p_destination_currency text, p_destination_network text, p_transaction_id text, p_session_created bigint); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.record_stripe_onramp_event(p_event_id text, p_event_created bigint, p_reference text, p_session_id text, p_status text, p_livemode boolean, p_wallet_address text, p_source_amount text, p_source_currency text, p_destination_amount text, p_destination_currency text, p_destination_network text, p_transaction_id text, p_session_created bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.record_stripe_onramp_event(p_event_id text, p_event_created bigint, p_reference text, p_session_id text, p_status text, p_livemode boolean, p_wallet_address text, p_source_amount text, p_source_currency text, p_destination_amount text, p_destination_currency text, p_destination_network text, p_transaction_id text, p_session_created bigint) TO service_role;


--
-- Name: FUNCTION reject_reward_ledger_mutation(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.reject_reward_ledger_mutation() FROM PUBLIC;
GRANT ALL ON FUNCTION public.reject_reward_ledger_mutation() TO service_role;


--
-- Name: FUNCTION release_pop_mint_lock(p_holder text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.release_pop_mint_lock(p_holder text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.release_pop_mint_lock(p_holder text) TO service_role;


--
-- Name: FUNCTION release_starter_txc_lock(p_holder text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.release_starter_txc_lock(p_holder text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.release_starter_txc_lock(p_holder text) TO service_role;


--
-- Name: FUNCTION restore_reward_ledger_credit(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.restore_reward_ledger_credit() FROM PUBLIC;
GRANT ALL ON FUNCTION public.restore_reward_ledger_credit() TO service_role;


--
-- Name: FUNCTION set_updated_at(); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.set_updated_at() FROM PUBLIC;
GRANT ALL ON FUNCTION public.set_updated_at() TO service_role;


--
-- Name: FUNCTION starter_txc_mark_failed(p_address text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.starter_txc_mark_failed(p_address text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.starter_txc_mark_failed(p_address text) TO service_role;


--
-- Name: FUNCTION starter_txc_mark_sent(p_address text, p_txid text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.starter_txc_mark_sent(p_address text, p_txid text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.starter_txc_mark_sent(p_address text, p_txid text) TO service_role;


--
-- Name: FUNCTION starter_txc_record_tx(p_address text, p_txid text, p_raw text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.starter_txc_record_tx(p_address text, p_txid text, p_raw text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.starter_txc_record_tx(p_address text, p_txid text, p_raw text) TO service_role;


--
-- Name: FUNCTION touch_onramp_orders(); Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON FUNCTION public.touch_onramp_orders() TO anon;
GRANT ALL ON FUNCTION public.touch_onramp_orders() TO authenticated;
GRANT ALL ON FUNCTION public.touch_onramp_orders() TO service_role;


--
-- Name: FUNCTION upsert_nectarpay_stores(p_rows jsonb, p_touch boolean); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.upsert_nectarpay_stores(p_rows jsonb, p_touch boolean) FROM PUBLIC;
GRANT ALL ON FUNCTION public.upsert_nectarpay_stores(p_rows jsonb, p_touch boolean) TO service_role;


--
-- Name: FUNCTION user_owns_email(_user_id uuid, _email text); Type: ACL; Schema: public; Owner: -
--

REVOKE ALL ON FUNCTION public.user_owns_email(_user_id uuid, _email text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.user_owns_email(_user_id uuid, _email text) TO service_role;


--
-- Name: TABLE app_releases; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.app_releases TO anon;
GRANT ALL ON TABLE public.app_releases TO authenticated;
GRANT ALL ON TABLE public.app_releases TO service_role;
GRANT SELECT,INSERT ON TABLE public.app_releases TO sandbox_exec;


--
-- Name: TABLE blast_campaigns; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.blast_campaigns TO anon;
GRANT ALL ON TABLE public.blast_campaigns TO authenticated;
GRANT ALL ON TABLE public.blast_campaigns TO service_role;
GRANT SELECT,INSERT ON TABLE public.blast_campaigns TO sandbox_exec;


--
-- Name: TABLE blast_recipients; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.blast_recipients TO anon;
GRANT ALL ON TABLE public.blast_recipients TO authenticated;
GRANT ALL ON TABLE public.blast_recipients TO service_role;
GRANT SELECT,INSERT ON TABLE public.blast_recipients TO sandbox_exec;


--
-- Name: TABLE bridge_customers; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.bridge_customers TO service_role;
GRANT SELECT,INSERT ON TABLE public.bridge_customers TO sandbox_exec;


--
-- Name: TABLE bridge_pilot_wallets; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.bridge_pilot_wallets TO service_role;
GRANT SELECT,INSERT ON TABLE public.bridge_pilot_wallets TO sandbox_exec;


--
-- Name: TABLE bridge_used_envelopes; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.bridge_used_envelopes TO service_role;
GRANT SELECT,INSERT ON TABLE public.bridge_used_envelopes TO sandbox_exec;


--
-- Name: TABLE checkin_adjustments; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.checkin_adjustments TO anon;
GRANT ALL ON TABLE public.checkin_adjustments TO authenticated;
GRANT ALL ON TABLE public.checkin_adjustments TO service_role;
GRANT SELECT,INSERT ON TABLE public.checkin_adjustments TO sandbox_exec;


--
-- Name: TABLE checkin_award_entitlements; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.checkin_award_entitlements TO anon;
GRANT ALL ON TABLE public.checkin_award_entitlements TO authenticated;
GRANT ALL ON TABLE public.checkin_award_entitlements TO service_role;
GRANT SELECT,INSERT ON TABLE public.checkin_award_entitlements TO sandbox_exec;


--
-- Name: TABLE claims; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.claims TO anon;
GRANT ALL ON TABLE public.claims TO authenticated;
GRANT ALL ON TABLE public.claims TO service_role;
GRANT SELECT,INSERT ON TABLE public.claims TO sandbox_exec;


--
-- Name: TABLE email_send_log; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.email_send_log TO anon;
GRANT ALL ON TABLE public.email_send_log TO authenticated;
GRANT ALL ON TABLE public.email_send_log TO service_role;
GRANT SELECT,INSERT ON TABLE public.email_send_log TO sandbox_exec;


--
-- Name: TABLE email_send_state; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.email_send_state TO anon;
GRANT ALL ON TABLE public.email_send_state TO authenticated;
GRANT ALL ON TABLE public.email_send_state TO service_role;
GRANT SELECT,INSERT ON TABLE public.email_send_state TO sandbox_exec;


--
-- Name: TABLE email_templates; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.email_templates TO anon;
GRANT ALL ON TABLE public.email_templates TO authenticated;
GRANT ALL ON TABLE public.email_templates TO service_role;
GRANT SELECT,INSERT ON TABLE public.email_templates TO sandbox_exec;


--
-- Name: TABLE email_unsubscribe_tokens; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.email_unsubscribe_tokens TO anon;
GRANT ALL ON TABLE public.email_unsubscribe_tokens TO authenticated;
GRANT ALL ON TABLE public.email_unsubscribe_tokens TO service_role;
GRANT SELECT,INSERT ON TABLE public.email_unsubscribe_tokens TO sandbox_exec;


--
-- Name: TABLE email_wallets; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.email_wallets TO anon;
GRANT ALL ON TABLE public.email_wallets TO authenticated;
GRANT ALL ON TABLE public.email_wallets TO service_role;
GRANT SELECT,INSERT ON TABLE public.email_wallets TO sandbox_exec;


--
-- Name: TABLE event_quiz_questions; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.event_quiz_questions TO anon;
GRANT ALL ON TABLE public.event_quiz_questions TO authenticated;
GRANT ALL ON TABLE public.event_quiz_questions TO service_role;
GRANT SELECT,INSERT ON TABLE public.event_quiz_questions TO sandbox_exec;


--
-- Name: TABLE event_rsvps; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.event_rsvps TO anon;
GRANT ALL ON TABLE public.event_rsvps TO authenticated;
GRANT ALL ON TABLE public.event_rsvps TO service_role;
GRANT SELECT,INSERT ON TABLE public.event_rsvps TO sandbox_exec;


--
-- Name: TABLE event_signups; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN,UPDATE ON TABLE public.event_signups TO anon;
GRANT SELECT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN,UPDATE ON TABLE public.event_signups TO authenticated;
GRANT ALL ON TABLE public.event_signups TO service_role;
GRANT SELECT,INSERT ON TABLE public.event_signups TO sandbox_exec;


--
-- Name: TABLE events; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.events TO anon;
GRANT ALL ON TABLE public.events TO authenticated;
GRANT ALL ON TABLE public.events TO service_role;
GRANT SELECT,INSERT ON TABLE public.events TO sandbox_exec;


--
-- Name: COLUMN events.id; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(id) ON TABLE public.events TO authenticated;
GRANT SELECT(id) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.name; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(name) ON TABLE public.events TO authenticated;
GRANT SELECT(name) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.description; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(description) ON TABLE public.events TO authenticated;
GRANT SELECT(description) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.cover_url; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(cover_url) ON TABLE public.events TO authenticated;
GRANT SELECT(cover_url) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.start_at; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(start_at) ON TABLE public.events TO authenticated;
GRANT SELECT(start_at) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.end_at; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(end_at) ON TABLE public.events TO authenticated;
GRANT SELECT(end_at) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.base_reward; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(base_reward) ON TABLE public.events TO authenticated;
GRANT SELECT(base_reward) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.referral_reward; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(referral_reward) ON TABLE public.events TO authenticated;
GRANT SELECT(referral_reward) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.created_by; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(created_by) ON TABLE public.events TO authenticated;
GRANT SELECT(created_by) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.created_at; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(created_at) ON TABLE public.events TO authenticated;
GRANT SELECT(created_at) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.updated_at; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(updated_at) ON TABLE public.events TO authenticated;
GRANT SELECT(updated_at) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.qr_active_minutes_before; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(qr_active_minutes_before) ON TABLE public.events TO authenticated;
GRANT SELECT(qr_active_minutes_before) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.slug; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(slug) ON TABLE public.events TO authenticated;
GRANT SELECT(slug) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.time_zone; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(time_zone) ON TABLE public.events TO authenticated;
GRANT SELECT(time_zone) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.org_id; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(org_id) ON TABLE public.events TO authenticated;
GRANT SELECT(org_id) ON TABLE public.events TO anon;


--
-- Name: COLUMN events.visibility; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT(visibility) ON TABLE public.events TO authenticated;
GRANT SELECT(visibility) ON TABLE public.events TO anon;


--
-- Name: TABLE game_plays; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.game_plays TO anon;
GRANT ALL ON TABLE public.game_plays TO authenticated;
GRANT ALL ON TABLE public.game_plays TO service_role;
GRANT SELECT,INSERT ON TABLE public.game_plays TO sandbox_exec;


--
-- Name: TABLE game_puzzles; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.game_puzzles TO anon;
GRANT ALL ON TABLE public.game_puzzles TO authenticated;
GRANT ALL ON TABLE public.game_puzzles TO service_role;
GRANT SELECT,INSERT ON TABLE public.game_puzzles TO sandbox_exec;


--
-- Name: TABLE games; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.games TO anon;
GRANT ALL ON TABLE public.games TO authenticated;
GRANT ALL ON TABLE public.games TO service_role;
GRANT SELECT,INSERT ON TABLE public.games TO sandbox_exec;


--
-- Name: TABLE give_recipients; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.give_recipients TO anon;
GRANT ALL ON TABLE public.give_recipients TO authenticated;
GRANT ALL ON TABLE public.give_recipients TO service_role;
GRANT SELECT,INSERT ON TABLE public.give_recipients TO sandbox_exec;


--
-- Name: TABLE hme_member_identities; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.hme_member_identities TO anon;
GRANT ALL ON TABLE public.hme_member_identities TO authenticated;
GRANT ALL ON TABLE public.hme_member_identities TO service_role;
GRANT SELECT,INSERT ON TABLE public.hme_member_identities TO sandbox_exec;


--
-- Name: TABLE hme_sso_nonces; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.hme_sso_nonces TO service_role;
GRANT SELECT,INSERT ON TABLE public.hme_sso_nonces TO sandbox_exec;


--
-- Name: TABLE market_news; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.market_news TO anon;
GRANT ALL ON TABLE public.market_news TO authenticated;
GRANT ALL ON TABLE public.market_news TO service_role;
GRANT SELECT,INSERT ON TABLE public.market_news TO sandbox_exec;


--
-- Name: TABLE market_requests; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.market_requests TO anon;
GRANT ALL ON TABLE public.market_requests TO authenticated;
GRANT ALL ON TABLE public.market_requests TO service_role;
GRANT SELECT,INSERT ON TABLE public.market_requests TO sandbox_exec;


--
-- Name: TABLE merchants; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.merchants TO anon;
GRANT ALL ON TABLE public.merchants TO authenticated;
GRANT ALL ON TABLE public.merchants TO service_role;
GRANT SELECT,INSERT ON TABLE public.merchants TO sandbox_exec;


--
-- Name: TABLE nectarpay_stores; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.nectarpay_stores TO anon;
GRANT ALL ON TABLE public.nectarpay_stores TO authenticated;
GRANT ALL ON TABLE public.nectarpay_stores TO service_role;
GRANT SELECT,INSERT ON TABLE public.nectarpay_stores TO sandbox_exec;


--
-- Name: TABLE nectarpay_sync_state; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.nectarpay_sync_state TO anon;
GRANT ALL ON TABLE public.nectarpay_sync_state TO authenticated;
GRANT ALL ON TABLE public.nectarpay_sync_state TO service_role;
GRANT SELECT,INSERT ON TABLE public.nectarpay_sync_state TO sandbox_exec;


--
-- Name: TABLE nfc_card_keys; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.nfc_card_keys TO anon;
GRANT ALL ON TABLE public.nfc_card_keys TO authenticated;
GRANT ALL ON TABLE public.nfc_card_keys TO service_role;
GRANT SELECT,INSERT ON TABLE public.nfc_card_keys TO sandbox_exec;


--
-- Name: TABLE nfc_cards; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.nfc_cards TO anon;
GRANT ALL ON TABLE public.nfc_cards TO authenticated;
GRANT ALL ON TABLE public.nfc_cards TO service_role;
GRANT SELECT,INSERT ON TABLE public.nfc_cards TO sandbox_exec;


--
-- Name: TABLE nfc_wallet_telegram; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.nfc_wallet_telegram TO anon;
GRANT ALL ON TABLE public.nfc_wallet_telegram TO authenticated;
GRANT ALL ON TABLE public.nfc_wallet_telegram TO service_role;
GRANT SELECT,INSERT ON TABLE public.nfc_wallet_telegram TO sandbox_exec;


--
-- Name: TABLE onramp_orders; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.onramp_orders TO anon;
GRANT ALL ON TABLE public.onramp_orders TO authenticated;
GRANT ALL ON TABLE public.onramp_orders TO service_role;
GRANT SELECT,INSERT ON TABLE public.onramp_orders TO sandbox_exec;


--
-- Name: TABLE organization_members; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.organization_members TO anon;
GRANT ALL ON TABLE public.organization_members TO authenticated;
GRANT ALL ON TABLE public.organization_members TO service_role;
GRANT SELECT,INSERT ON TABLE public.organization_members TO sandbox_exec;


--
-- Name: TABLE organization_wallet_secrets; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.organization_wallet_secrets TO anon;
GRANT ALL ON TABLE public.organization_wallet_secrets TO authenticated;
GRANT ALL ON TABLE public.organization_wallet_secrets TO service_role;
GRANT SELECT,INSERT ON TABLE public.organization_wallet_secrets TO sandbox_exec;


--
-- Name: TABLE organizations; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN,UPDATE ON TABLE public.organizations TO anon;
GRANT SELECT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN,UPDATE ON TABLE public.organizations TO authenticated;
GRANT ALL ON TABLE public.organizations TO service_role;
GRANT SELECT,INSERT ON TABLE public.organizations TO sandbox_exec;


--
-- Name: TABLE pop_balance_mirror; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.pop_balance_mirror TO anon;
GRANT ALL ON TABLE public.pop_balance_mirror TO authenticated;
GRANT ALL ON TABLE public.pop_balance_mirror TO service_role;
GRANT SELECT,INSERT ON TABLE public.pop_balance_mirror TO sandbox_exec;


--
-- Name: TABLE pop_claims; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.pop_claims TO service_role;
GRANT SELECT,INSERT ON TABLE public.pop_claims TO sandbox_exec;


--
-- Name: TABLE pop_markets; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.pop_markets TO anon;
GRANT ALL ON TABLE public.pop_markets TO authenticated;
GRANT ALL ON TABLE public.pop_markets TO service_role;
GRANT SELECT,INSERT ON TABLE public.pop_markets TO sandbox_exec;


--
-- Name: TABLE pop_mint_lock; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.pop_mint_lock TO anon;
GRANT ALL ON TABLE public.pop_mint_lock TO authenticated;
GRANT ALL ON TABLE public.pop_mint_lock TO service_role;
GRANT SELECT,INSERT ON TABLE public.pop_mint_lock TO sandbox_exec;


--
-- Name: TABLE profiles; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.profiles TO anon;
GRANT ALL ON TABLE public.profiles TO authenticated;
GRANT ALL ON TABLE public.profiles TO service_role;
GRANT SELECT,INSERT ON TABLE public.profiles TO sandbox_exec;


--
-- Name: TABLE push_campaigns; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.push_campaigns TO anon;
GRANT ALL ON TABLE public.push_campaigns TO authenticated;
GRANT ALL ON TABLE public.push_campaigns TO service_role;
GRANT SELECT,INSERT ON TABLE public.push_campaigns TO sandbox_exec;


--
-- Name: TABLE push_devices; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.push_devices TO anon;
GRANT ALL ON TABLE public.push_devices TO authenticated;
GRANT ALL ON TABLE public.push_devices TO service_role;
GRANT SELECT,INSERT ON TABLE public.push_devices TO sandbox_exec;


--
-- Name: TABLE qr_codes; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.qr_codes TO anon;
GRANT ALL ON TABLE public.qr_codes TO authenticated;
GRANT ALL ON TABLE public.qr_codes TO service_role;
GRANT SELECT,INSERT ON TABLE public.qr_codes TO sandbox_exec;


--
-- Name: TABLE qr_redemptions; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.qr_redemptions TO anon;
GRANT ALL ON TABLE public.qr_redemptions TO authenticated;
GRANT ALL ON TABLE public.qr_redemptions TO service_role;
GRANT SELECT,INSERT ON TABLE public.qr_redemptions TO sandbox_exec;


--
-- Name: TABLE referrals; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.referrals TO anon;
GRANT ALL ON TABLE public.referrals TO authenticated;
GRANT ALL ON TABLE public.referrals TO service_role;
GRANT SELECT,INSERT ON TABLE public.referrals TO sandbox_exec;


--
-- Name: TABLE reward_ledger; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.reward_ledger TO anon;
GRANT ALL ON TABLE public.reward_ledger TO authenticated;
GRANT ALL ON TABLE public.reward_ledger TO service_role;
GRANT SELECT,INSERT ON TABLE public.reward_ledger TO sandbox_exec;


--
-- Name: TABLE reward_programs; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.reward_programs TO anon;
GRANT ALL ON TABLE public.reward_programs TO authenticated;
GRANT ALL ON TABLE public.reward_programs TO service_role;
GRANT SELECT,INSERT ON TABLE public.reward_programs TO sandbox_exec;


--
-- Name: TABLE reward_rules; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.reward_rules TO anon;
GRANT ALL ON TABLE public.reward_rules TO authenticated;
GRANT ALL ON TABLE public.reward_rules TO service_role;
GRANT SELECT,INSERT ON TABLE public.reward_rules TO sandbox_exec;


--
-- Name: TABLE starter_txc_grants; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.starter_txc_grants TO sandbox_exec;
GRANT SELECT ON TABLE public.starter_txc_grants TO service_role;


--
-- Name: TABLE starter_txc_lock; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.starter_txc_lock TO sandbox_exec;


--
-- Name: TABLE stripe_onramp_events; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.stripe_onramp_events TO sandbox_exec;
GRANT SELECT,INSERT ON TABLE public.stripe_onramp_events TO service_role;


--
-- Name: TABLE stripe_onramp_sessions; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.stripe_onramp_sessions TO sandbox_exec;
GRANT SELECT,INSERT,UPDATE ON TABLE public.stripe_onramp_sessions TO service_role;


--
-- Name: TABLE suppressed_emails; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.suppressed_emails TO anon;
GRANT ALL ON TABLE public.suppressed_emails TO authenticated;
GRANT ALL ON TABLE public.suppressed_emails TO service_role;
GRANT SELECT,INSERT ON TABLE public.suppressed_emails TO sandbox_exec;


--
-- Name: TABLE trivia_bank; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.trivia_bank TO anon;
GRANT ALL ON TABLE public.trivia_bank TO authenticated;
GRANT ALL ON TABLE public.trivia_bank TO service_role;
GRANT SELECT,INSERT ON TABLE public.trivia_bank TO sandbox_exec;


--
-- Name: TABLE usdc_receiving_addresses; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.usdc_receiving_addresses TO sandbox_exec;
GRANT SELECT,INSERT ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.rails; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(rails) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.min_usd; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(min_usd) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.max_usd; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(max_usd) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.fee_bps; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(fee_bps) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.enabled; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(enabled) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.checked_at; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(checked_at) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: COLUMN usdc_receiving_addresses.check_failed_at; Type: ACL; Schema: public; Owner: -
--

GRANT UPDATE(check_failed_at) ON TABLE public.usdc_receiving_addresses TO service_role;


--
-- Name: TABLE usdc_registration_slots; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.usdc_registration_slots TO sandbox_exec;
GRANT SELECT ON TABLE public.usdc_registration_slots TO service_role;


--
-- Name: TABLE usdc_tsd_attempts; Type: ACL; Schema: public; Owner: -
--

GRANT SELECT,INSERT ON TABLE public.usdc_tsd_attempts TO sandbox_exec;
GRANT SELECT ON TABLE public.usdc_tsd_attempts TO service_role;


--
-- Name: TABLE user_roles; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.user_roles TO anon;
GRANT ALL ON TABLE public.user_roles TO authenticated;
GRANT ALL ON TABLE public.user_roles TO service_role;
GRANT SELECT,INSERT ON TABLE public.user_roles TO sandbox_exec;


--
-- Name: TABLE wallet_backups; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.wallet_backups TO service_role;
GRANT SELECT,INSERT ON TABLE public.wallet_backups TO sandbox_exec;


--
-- Name: TABLE wallet_vault_backups; Type: ACL; Schema: public; Owner: -
--

GRANT ALL ON TABLE public.wallet_vault_backups TO anon;
GRANT ALL ON TABLE public.wallet_vault_backups TO authenticated;
GRANT ALL ON TABLE public.wallet_vault_backups TO service_role;
GRANT SELECT,INSERT ON TABLE public.wallet_vault_backups TO sandbox_exec;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT SELECT,USAGE ON SEQUENCES TO sandbox_exec;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON SEQUENCES TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR FUNCTIONS; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON FUNCTIONS TO service_role;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT SELECT,INSERT ON TABLES TO sandbox_exec;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: -
--

ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO postgres;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public GRANT ALL ON TABLES TO service_role;


--
-- PostgreSQL database dump complete
--

\unrestrict B8rVmDVoHf7JsgblQQVSKhf1nTmD1jqQXDgf7uADGFQligcydqb7PzyM6r0AmhT

