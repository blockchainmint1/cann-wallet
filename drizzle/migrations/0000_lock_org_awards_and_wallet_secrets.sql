DROP POLICY IF EXISTS "Org admins manage pop_awards" ON public.pop_awards;

DROP POLICY IF EXISTS "Owners read wallet secret" ON public.organization_wallet_secrets;
DROP POLICY IF EXISTS "Owners insert wallet secret" ON public.organization_wallet_secrets;
DROP POLICY IF EXISTS "Owners update wallet secret" ON public.organization_wallet_secrets;
DROP POLICY IF EXISTS "Owners delete wallet secret" ON public.organization_wallet_secrets;

COMMENT ON TABLE public.organization_wallet_secrets IS 'Server-only: row-level security on with no policies. Read and written only by the service role.';