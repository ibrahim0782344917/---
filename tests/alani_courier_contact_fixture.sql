-- Standalone disposable CI database. Synthetic UUIDs and phone number only.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE SCHEMA private_checkout;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid NOT NULL REFERENCES auth.users(id),not_after timestamptz,aal text NOT NULL DEFAULT 'aal1');
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
CREATE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}'::jsonb)$$;
CREATE FUNCTION public.shitreed_verified_admin_role() RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $fixture_admin$
 SELECT CASE WHEN auth.uid()='eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee' AND auth.jwt()->>'aal'='aal2'
 AND EXISTS(SELECT 1 FROM auth.sessions s WHERE s.user_id=auth.uid() AND s.id::text=auth.jwt()->>'session_id' AND s.aal='aal2' AND (s.not_after IS NULL OR s.not_after>now()))
 THEN 'super_admin' END
$fixture_admin$;
CREATE TABLE public.orders(id uuid PRIMARY KEY,buyer_id uuid REFERENCES auth.users(id),store_id uuid,status text,phone text,delivered_at timestamptz);
CREATE TABLE public.alani_delivery_jobs(order_id uuid PRIMARY KEY REFERENCES public.orders(id),store_id uuid,courier_id uuid,picked_up_at timestamptz,delivered_at timestamptz);
CREATE TABLE public.alani_delivery_couriers(store_id uuid,courier_id uuid,enabled boolean,PRIMARY KEY(store_id,courier_id));
CREATE TABLE public.order_status_history(id uuid PRIMARY KEY,order_id uuid REFERENCES public.orders(id),new_status text,changed_at timestamptz DEFAULT now());
CREATE TABLE private_checkout.alani_order_notification_reads(user_id uuid,event_id uuid,read_at timestamptz DEFAULT now(),PRIMARY KEY(user_id,event_id));
INSERT INTO auth.users VALUES ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),('cccccccc-cccc-4ccc-8ccc-cccccccccccc'),('dddddddd-dddd-4ddd-8ddd-dddddddddddd'),('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
INSERT INTO auth.sessions(id,user_id) SELECT id,id FROM auth.users;
INSERT INTO public.orders VALUES ('11111111-1111-4111-8111-111111111111','cccccccc-cccc-4ccc-8ccc-cccccccccccc','25091ca2-c0da-416c-b634-81b188ee66be','out_for_delivery','07700000000',null);
INSERT INTO public.alani_delivery_jobs VALUES ('11111111-1111-4111-8111-111111111111','25091ca2-c0da-416c-b634-81b188ee66be','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',now(),null);
INSERT INTO public.alani_delivery_couriers VALUES ('25091ca2-c0da-416c-b634-81b188ee66be','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true);
INSERT INTO public.order_status_history(id,order_id,new_status) VALUES ('33333333-3333-4333-8333-333333333333','11111111-1111-4111-8111-111111111111','out_for_delivery');
