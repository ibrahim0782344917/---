-- Run only against fixture in disposable CI.
SELECT 1/CASE WHEN NOT has_function_privilege('anon','public.alani_courier_contact(uuid)','EXECUTE') AND NOT has_table_privilege('authenticated','private_checkout.alani_delivery_notices','SELECT') AND NOT has_function_privilege('authenticated','private_checkout.alani_delivery_actor()','EXECUTE') THEN 1 ELSE 0 END AS closed_permissions;
SELECT set_config('request.jwt.claim.sub','dddddddd-dddd-4ddd-8ddd-dddddddddddd',false),set_config('request.jwt.claims','{"session_id":"dddddddd-dddd-4ddd-8ddd-dddddddddddd","aal":"aal1"}',false);
SET ROLE authenticated;
DO $$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'CONTACT_NOT_AVAILABLE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_courier_notify('11111111-1111-4111-8111-111111111111','courier_near'); RAISE EXCEPTION 'LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'NOTICE_NOT_AVAILABLE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_admin_delivery_templates(); RAISE EXCEPTION 'LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'ADMIN_PERMISSION_DENIED' THEN RAISE; END IF; END;
END $$;
SELECT 1/CASE WHEN jsonb_array_length(public.alani_order_notifications())=0 THEN 1 ELSE 0 END AS buyer_isolation;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',false),set_config('request.jwt.claims','{"session_id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","aal":"aal1"}',false);
SET ROLE authenticated;
SELECT 1/CASE WHEN public.alani_courier_contact('11111111-1111-4111-8111-111111111111')='07700000000' THEN 1 ELSE 0 END AS assigned_phone;
SELECT 1/CASE WHEN public.alani_courier_notify('11111111-1111-4111-8111-111111111111','courier_near')='sent' THEN 1 ELSE 0 END AS first_notice;
SELECT 1/CASE WHEN public.alani_courier_notify('11111111-1111-4111-8111-111111111111','courier_near')='duplicate' THEN 1 ELSE 0 END AS duplicate_suppressed;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','cccccccc-cccc-4ccc-8ccc-cccccccccccc',false),set_config('request.jwt.claims','{"session_id":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","aal":"aal1"}',false);
SET ROLE authenticated;
SELECT 1/CASE WHEN jsonb_array_length(public.alani_order_notifications())=2 THEN 1 ELSE 0 END AS customer_inbox;
SELECT 1/CASE WHEN public.alani_read_notification((SELECT (x->>'event_id')::uuid FROM jsonb_array_elements(public.alani_order_notifications()) x WHERE x->>'new_status'='courier_near')) THEN 1 ELSE 0 END AS mark_read;
SELECT 1/CASE WHEN EXISTS(SELECT 1 FROM jsonb_array_elements(public.alani_order_notifications()) x WHERE x->>'new_status'='courier_near' AND x->>'is_read'='true') THEN 1 ELSE 0 END AS read_persisted;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',false),set_config('request.jwt.claims','{"session_id":"eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee","aal":"aal1"}',false);
SET ROLE authenticated;
DO $$ BEGIN
 BEGIN PERFORM public.alani_admin_set_delivery_template('courier_near','test'); RAISE EXCEPTION 'LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'ADMIN_PERMISSION_DENIED' THEN RAISE; END IF; END;
END $$;
RESET ROLE;
SELECT set_config('request.jwt.claims','{"session_id":"eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee","aal":"aal2"}',false);
SET ROLE authenticated;
DO $mfa_check$ BEGIN
 BEGIN PERFORM public.alani_admin_delivery_templates(); RAISE EXCEPTION 'MFA_BYPASS'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'ADMIN_PERMISSION_DENIED' THEN RAISE; END IF; END;
END $mfa_check$;
RESET ROLE;
UPDATE auth.sessions SET aal='aal2' WHERE user_id='eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
SET ROLE authenticated;
SELECT 1/CASE WHEN public.alani_admin_set_delivery_template('courier_near','قريب من عنوانك') THEN 1 ELSE 0 END AS admin_template_change;
RESET ROLE;
SELECT 1/CASE WHEN (SELECT count(*) FROM private_checkout.alani_delivery_template_audit)=1 THEN 1 ELSE 0 END AS audit_saved;
UPDATE public.orders SET status='delivered',delivered_at=now() WHERE id='11111111-1111-4111-8111-111111111111';
SELECT set_config('request.jwt.claim.sub','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',false),set_config('request.jwt.claims','{"session_id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","aal":"aal1"}',false);
SET ROLE authenticated;
DO $$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'CONTACT_NOT_AVAILABLE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_courier_notify('11111111-1111-4111-8111-111111111111','courier_arrived'); RAISE EXCEPTION 'LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'NOTICE_NOT_AVAILABLE' THEN RAISE; END IF; END;
END $$;
RESET ROLE;
SELECT 'PASS: assigned contact, customer isolation, notice deduplication, MFA, audit and post-delivery denial' AS result;

-- Extended synthetic negative cases, without weakening the original assertions.
SELECT 1/CASE WHEN NOT has_function_privilege('anon','public.alani_courier_notify(uuid,text)','EXECUTE')
 AND NOT has_function_privilege('anon','public.alani_admin_delivery_templates()','EXECUTE')
 AND NOT has_function_privilege('anon','public.alani_admin_set_delivery_template(text,text)','EXECUTE')
 AND NOT has_function_privilege('anon','public.alani_order_notifications()','EXECUTE')
 AND NOT has_function_privilege('anon','public.alani_read_notification(uuid)','EXECUTE')
 AND NOT has_table_privilege('authenticated','private_checkout.alani_delivery_template_audit','SELECT')
 AND NOT has_table_privilege('authenticated','private_checkout.alani_delivery_templates','UPDATE')
 THEN 1 ELSE 0 END AS all_sensitive_grants_closed;
UPDATE public.orders SET status='out_for_delivery',delivered_at=null WHERE id='11111111-1111-4111-8111-111111111111';
UPDATE public.alani_delivery_jobs SET picked_up_at=null;
SET ROLE authenticated;
DO $before_pickup$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'BEFORE_PICKUP_LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'CONTACT_NOT_AVAILABLE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_courier_notify('11111111-1111-4111-8111-111111111111','courier_arrived'); RAISE EXCEPTION 'BEFORE_PICKUP_NOTICE'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'NOTICE_NOT_AVAILABLE' THEN RAISE; END IF; END;
END $before_pickup$;
RESET ROLE;
UPDATE public.alani_delivery_jobs SET picked_up_at=now();
UPDATE public.alani_delivery_couriers SET enabled=false;
SET ROLE authenticated;
DO $disabled$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'DISABLED_LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'CONTACT_NOT_AVAILABLE' THEN RAISE; END IF; END;
END $disabled$;
RESET ROLE;
UPDATE public.alani_delivery_couriers SET enabled=true;
UPDATE auth.sessions SET not_after=now()-interval '1 second' WHERE user_id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
SET ROLE authenticated;
DO $expired$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'EXPIRED_LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'SESSION_EXPIRED' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_courier_notify('11111111-1111-4111-8111-111111111111','courier_near'); RAISE EXCEPTION 'EXPIRED_NOTICE'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'SESSION_EXPIRED' THEN RAISE; END IF; END;
END $expired$;
RESET ROLE;
UPDATE auth.sessions SET not_after=null WHERE user_id='bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
SELECT set_config('request.jwt.claims','{"session_id":"cccccccc-cccc-4ccc-8ccc-cccccccccccc","aal":"aal1"}',false);
SET ROLE authenticated;
DO $wrong_session$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'OTHER_SESSION_LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'SESSION_EXPIRED' THEN RAISE; END IF; END;
END $wrong_session$;
RESET ROLE;
SELECT set_config('request.jwt.claims','{"session_id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb","aal":"aal1"}',false);
SET ROLE authenticated;
DO $invalid_notice$ BEGIN
 BEGIN PERFORM public.alani_courier_notify('11111111-1111-4111-8111-111111111111','delivered'); RAISE EXCEPTION 'STATUS_SPOOF'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'INVALID_NOTICE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_courier_notify('11111111-1111-4111-8111-111111111111',null); RAISE EXCEPTION 'NULL_NOTICE'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'INVALID_NOTICE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_read_notification('33333333-3333-4333-8333-333333333333'); RAISE EXCEPTION 'OTHER_READ'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'NOTIFICATION_NOT_AVAILABLE' THEN RAISE; END IF; END;
END $invalid_notice$;
RESET ROLE;
UPDATE public.orders SET status='cancelled' WHERE id='11111111-1111-4111-8111-111111111111';
SET ROLE authenticated;
DO $cancelled$ BEGIN
 BEGIN PERFORM public.alani_courier_contact('11111111-1111-4111-8111-111111111111'); RAISE EXCEPTION 'CANCELLED_LEAK'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'CONTACT_NOT_AVAILABLE' THEN RAISE; END IF; END;
END $cancelled$;
RESET ROLE;
SELECT set_config('request.jwt.claim.sub','eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',false),set_config('request.jwt.claims','{"session_id":"eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee","aal":"aal2"}',false);
SET ROLE authenticated;
DO $template$ BEGIN
 BEGIN PERFORM public.alani_admin_set_delivery_template('courier_near',repeat('x',181)); RAISE EXCEPTION 'LONG_TEMPLATE'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'INVALID_TEMPLATE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_admin_set_delivery_template('courier_near',' '); RAISE EXCEPTION 'EMPTY_TEMPLATE'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'INVALID_TEMPLATE' THEN RAISE; END IF; END;
 BEGIN PERFORM public.alani_admin_set_delivery_template('unknown','test'); RAISE EXCEPTION 'UNKNOWN_KIND'; EXCEPTION WHEN OTHERS THEN IF SQLERRM<>'UNKNOWN_TEMPLATE' THEN RAISE; END IF; END;
END $template$;
RESET ROLE;
SELECT 'PASS: expanded grants, pickup, disabled courier, expired/wrong session, invalid notice, cancellation, template input, MFA session' AS result;
