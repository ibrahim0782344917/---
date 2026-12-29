-- Reviewed candidate; do not apply during task 3. Retain existing platform-wide verified staff roles.
BEGIN;
CREATE OR REPLACE FUNCTION public.shitreed_admin_order_detail(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_role text := public.shitreed_verified_admin_role();
 v_order jsonb;
begin
 if v_role not in ('super_admin','operations','support') or v_role is null
   then raise exception 'ADMIN_ACCESS_REQUIRED'; end if;
 if p_order_id is null then raise exception 'INVALID_ORDER_ID'; end if;
 select to_jsonb(o) into v_order from (
   select id,buyer_id,store_id,status,payment_method,total_iqd,
     delivery_fee_iqd,delivered_at,delivery_address,phone,notes,created_at,updated_at
   from public.orders where id=p_order_id
 ) o;
 if v_order is null then raise exception 'ORDER_NOT_FOUND'; end if;
 return jsonb_build_object('order',v_order,
  'items',coalesce((select jsonb_agg(to_jsonb(i) order by i.product_name)
    from (select product_id,product_name,unit_price_iqd,quantity,line_total_iqd
      from public.order_items where order_id=p_order_id) i),'[]'::jsonb),
  'history',coalesce((select jsonb_agg(to_jsonb(h) order by h.changed_at)
    from (select old_status,new_status,changed_by,changed_at
      from public.order_status_history where order_id=p_order_id) h),'[]'::jsonb));
end;
$function$;
REVOKE ALL ON FUNCTION public.shitreed_admin_order_detail(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.shitreed_admin_order_detail(uuid) TO authenticated;
COMMIT;
