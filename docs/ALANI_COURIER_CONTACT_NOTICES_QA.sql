-- QA candidate: apply only after synthetic SQL checks, backup and explicit rollout review.
-- Does not activate FCM, send external messages, expose tables or modify order status.
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';
CREATE TABLE private_checkout.alani_delivery_templates (
 kind text PRIMARY KEY CHECK (kind IN ('placed','accepted','preparing','ready','out_for_delivery','delivered','cancelled','rejected','courier_near','courier_arrived')),
 message text NOT NULL CHECK(char_length(btrim(message)) BETWEEN 1 AND 180),
 updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
 updated_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO private_checkout.alani_delivery_templates(kind,message) VALUES
 ('placed','تم استلام طلبك.'),('accepted','تم تأكيد طلبك من السيد إبراهيم العاني.'),
 ('preparing','طلبك قيد التجهيز.'),('ready','طلبك جاهز للتوصيل.'),
 ('out_for_delivery','طلبك بالطريق إليك، يرجى إبقاء هاتفك متاحاً.'),
 ('delivered','تم تسليم طلبك. شكراً لثقتك بنا.'),
 ('cancelled','تم إلغاء الطلب.'),('rejected','تعذر قبول الطلب.'),
 ('courier_near','مندوب التوصيل قريب من عنوانك.'),('courier_arrived','مندوب التوصيل بانتظارك عند العنوان المحدد.');
CREATE TABLE private_checkout.alani_delivery_notices (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
 kind text NOT NULL CHECK(kind IN ('courier_near','courier_arrived')),
 message text NOT NULL CHECK(char_length(message) BETWEEN 1 AND 180),
 created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 read_at timestamptz,
 UNIQUE(order_id,kind)
);
CREATE TABLE private_checkout.alani_delivery_template_audit (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 kind text NOT NULL, old_message text NOT NULL, new_message text NOT NULL,
 changed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
 changed_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE private_checkout.alani_delivery_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE private_checkout.alani_delivery_notices ENABLE ROW LEVEL SECURITY;
ALTER TABLE private_checkout.alani_delivery_template_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private_checkout.alani_delivery_templates,private_checkout.alani_delivery_notices,private_checkout.alani_delivery_template_audit FROM PUBLIC,anon,authenticated;

-- Internal helpers: no client execution. Invoked under the narrow public wrappers.
CREATE FUNCTION private_checkout.alani_delivery_actor()
RETURNS uuid LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE a uuid:=(SELECT auth.uid());
BEGIN
 IF a IS NULL THEN RAISE EXCEPTION 'LOGIN_REQUIRED'; END IF;
 IF NOT EXISTS(SELECT 1 FROM auth.sessions s WHERE s.user_id=a AND s.id::text=(auth.jwt()->>'session_id') AND (s.not_after IS NULL OR s.not_after>now())) THEN
   RAISE EXCEPTION 'SESSION_EXPIRED';
 END IF;
 RETURN a;
END $$;
CREATE FUNCTION private_checkout.alani_delivery_admin_actor()
RETURNS uuid LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_actor();
BEGIN
 IF COALESCE(public.shitreed_verified_admin_role(),'')<>'super_admin' OR COALESCE(auth.jwt()->>'aal','')<>'aal2' THEN
  RAISE EXCEPTION 'ADMIN_PERMISSION_DENIED';
 END IF;
 RETURN a;
END $$;
REVOKE ALL ON FUNCTION private_checkout.alani_delivery_actor(),private_checkout.alani_delivery_admin_actor() FROM PUBLIC,anon,authenticated;

CREATE FUNCTION public.alani_courier_contact(p_order_id uuid)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_actor(); p text;
BEGIN
 SELECT o.phone INTO p
 FROM public.orders o JOIN public.alani_delivery_jobs j ON j.order_id=o.id AND j.store_id=o.store_id
 JOIN public.alani_delivery_couriers c ON c.store_id=j.store_id AND c.courier_id=j.courier_id
 WHERE o.id=p_order_id AND o.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid
 AND j.courier_id=a AND c.enabled AND o.buyer_id<>a AND o.status='out_for_delivery'
 AND j.picked_up_at IS NOT NULL AND j.delivered_at IS NULL AND o.delivered_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'CONTACT_NOT_AVAILABLE'; END IF;
 RETURN nullif(btrim(p),'');
END $$;

CREATE FUNCTION public.alani_courier_notify(p_order_id uuid,p_kind text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_actor(); msg text; inserted int;
BEGIN
 IF p_kind IS NULL OR p_kind NOT IN ('courier_near','courier_arrived') THEN RAISE EXCEPTION 'INVALID_NOTICE'; END IF;
 -- Lock the order first, consistent with delivery lifecycle; recheck active assignment.
 PERFORM 1 FROM public.orders o WHERE o.id=p_order_id AND o.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid
 AND o.status='out_for_delivery' AND o.delivered_at IS NULL AND o.buyer_id<>a FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'NOTICE_NOT_AVAILABLE'; END IF;
 PERFORM 1 FROM public.alani_delivery_jobs j JOIN public.alani_delivery_couriers c ON c.store_id=j.store_id AND c.courier_id=j.courier_id
 WHERE j.order_id=p_order_id AND j.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid AND j.courier_id=a AND c.enabled
 AND j.picked_up_at IS NOT NULL AND j.delivered_at IS NULL FOR SHARE OF j,c;
 IF NOT FOUND THEN RAISE EXCEPTION 'NOTICE_NOT_AVAILABLE'; END IF;
 SELECT message INTO STRICT msg FROM private_checkout.alani_delivery_templates WHERE kind=p_kind;
 INSERT INTO private_checkout.alani_delivery_notices(order_id,kind,message,created_by)
 VALUES(p_order_id,p_kind,msg,a) ON CONFLICT(order_id,kind) DO NOTHING;
 GET DIAGNOSTICS inserted=ROW_COUNT;
 RETURN CASE WHEN inserted=1 THEN 'sent' ELSE 'duplicate' END;
END $$;

CREATE FUNCTION public.alani_admin_delivery_templates()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_admin_actor(); result jsonb;
BEGIN
 SELECT coalesce(jsonb_agg(jsonb_build_object('kind',kind,'message',message) ORDER BY kind),'[]'::jsonb)
 INTO result FROM private_checkout.alani_delivery_templates;
 RETURN result;
END $$;
CREATE FUNCTION public.alani_admin_set_delivery_template(p_kind text,p_message text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_admin_actor(); msg text:=btrim(p_message); old text;
BEGIN
 IF msg IS NULL OR char_length(msg) NOT BETWEEN 1 AND 180 OR msg ~ '[[:cntrl:]]' THEN RAISE EXCEPTION 'INVALID_TEMPLATE'; END IF;
 SELECT message INTO old FROM private_checkout.alani_delivery_templates WHERE kind=p_kind FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'UNKNOWN_TEMPLATE'; END IF;
 IF old=msg THEN RETURN true; END IF;
 UPDATE private_checkout.alani_delivery_templates SET message=msg,updated_by=a,updated_at=now() WHERE kind=p_kind;
 INSERT INTO private_checkout.alani_delivery_template_audit(kind,old_message,new_message,changed_by) VALUES(p_kind,old,msg,a);
 RETURN true;
END $$;

-- Preserve existing RPC signatures and existing order-event read acknowledgments.
-- Status messages are derived automatically from the existing order history.
-- Editing a status template changes display text on historical status rows too.
-- Courier manual notices store the message at time of sending.
CREATE OR REPLACE FUNCTION public.alani_order_notifications()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_actor(); result jsonb;
BEGIN
 SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.changed_at DESC,t.event_id),'[]'::jsonb) INTO result
 FROM (
 SELECT h.id AS event_id,h.order_id,h.new_status,h.changed_at,r.read_at IS NOT NULL AS is_read,tm.message
 FROM public.order_status_history h JOIN public.orders o ON o.id=h.order_id
 LEFT JOIN private_checkout.alani_order_notification_reads r ON r.event_id=h.id AND r.user_id=a
 LEFT JOIN private_checkout.alani_delivery_templates tm ON tm.kind=h.new_status
 WHERE o.buyer_id=a AND o.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid
 UNION ALL
 SELECT n.id,n.order_id,n.kind,n.created_at,n.read_at IS NOT NULL,n.message
 FROM private_checkout.alani_delivery_notices n JOIN public.orders o ON o.id=n.order_id
 WHERE o.buyer_id=a AND o.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid
 ORDER BY changed_at DESC,event_id LIMIT 100
 ) t;
 RETURN result;
END $$;
CREATE OR REPLACE FUNCTION public.alani_read_notification(p_event_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a uuid:=private_checkout.alani_delivery_actor();
BEGIN
 IF EXISTS(SELECT 1 FROM public.order_status_history h JOIN public.orders o ON o.id=h.order_id WHERE h.id=p_event_id AND o.buyer_id=a AND o.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid) THEN
  INSERT INTO private_checkout.alani_order_notification_reads(user_id,event_id) VALUES(a,p_event_id) ON CONFLICT DO NOTHING;
  RETURN true;
 END IF;
 UPDATE private_checkout.alani_delivery_notices n SET read_at=coalesce(n.read_at,now())
 FROM public.orders o WHERE n.id=p_event_id AND o.id=n.order_id AND o.buyer_id=a AND o.store_id='25091ca2-c0da-416c-b634-81b188ee66be'::uuid;
 IF NOT FOUND THEN RAISE EXCEPTION 'NOTIFICATION_NOT_AVAILABLE'; END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.alani_courier_contact(uuid),public.alani_courier_notify(uuid,text),public.alani_admin_delivery_templates(),public.alani_admin_set_delivery_template(text,text),public.alani_order_notifications(),public.alani_read_notification(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.alani_courier_contact(uuid),public.alani_courier_notify(uuid,text),public.alani_admin_delivery_templates(),public.alani_admin_set_delivery_template(text,text),public.alani_order_notifications(),public.alani_read_notification(uuid) TO authenticated;
COMMIT;
