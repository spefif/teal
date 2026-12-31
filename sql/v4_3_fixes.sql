-- Run AFTER the v4.2 schema.
BEGIN;
-- Revocation also follows the login session, which the app cannot forge or omit
ALTER TABLE device_sessions ADD COLUMN IF NOT EXISTS auth_session TEXT;
CREATE OR REPLACE FUNCTION public.stamp_session() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.member_id = (my_raw_member()).id AND NOT NEW.is_revoked THEN
    NEW.auth_session := auth.jwt() ->> 'session_id';
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS zz_stamp_session ON device_sessions;
CREATE TRIGGER zz_stamp_session BEFORE INSERT OR UPDATE ON device_sessions
  FOR EACH ROW EXECUTE FUNCTION stamp_session();
CREATE OR REPLACE FUNCTION public.my_member() RETURNS public.team_members
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT m.* FROM my_raw_member() m WHERE m.id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM device_sessions d WHERE d.shop_id = m.shop_id AND d.member_id = m.id
      AND d.is_revoked AND (d.device_id = current_device_id()
        OR d.auth_session = auth.jwt() ->> 'session_id')) $$;

-- Users without cost access cannot overwrite purchase costs
CREATE OR REPLACE FUNCTION public.guard_po_cost() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT my_can('cost') THEN
    IF TG_OP = 'UPDATE' THEN NEW.unit_cost := OLD.unit_cost;
    ELSE NEW.unit_cost := COALESCE((SELECT cost_price FROM products
      WHERE id = NEW.product_id AND shop_id = NEW.shop_id), 0); END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS guard_po_cost ON purchase_orders;
CREATE TRIGGER guard_po_cost BEFORE INSERT OR UPDATE ON purchase_orders
  FOR EACH ROW EXECUTE FUNCTION guard_po_cost();

-- Lock the product before stock is totalled, and require a real sale line
CREATE OR REPLACE FUNCTION public.lock_and_check_move() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM 1 FROM products WHERE id = NEW.product_id AND shop_id = NEW.shop_id FOR UPDATE;
  IF auth.uid() IS NOT NULL AND NEW.reason = 'SALE' AND
    -NEW.delta_qty + COALESCE((SELECT -sum(delta_qty) FROM stock_movements
       WHERE shop_id = NEW.shop_id AND ref_id = NEW.ref_id AND product_id = NEW.product_id
         AND reason = 'SALE' AND id <> NEW.id), 0)
    > COALESCE((SELECT sum(quantity_sold) FROM sale_items WHERE shop_id = NEW.shop_id
         AND sale_id = NEW.ref_id AND product_id = NEW.product_id), 0) + 0.000001
  THEN RAISE EXCEPTION 'Stock movement has no matching sale'; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS a_lock_and_check ON stock_movements;
CREATE TRIGGER a_lock_and_check BEFORE INSERT ON stock_movements
  FOR EACH ROW EXECUTE FUNCTION lock_and_check_move();

-- Reactivating a member restores their devices
CREATE OR REPLACE FUNCTION public.restore_devices() RETURNS trigger LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.is_active AND NOT OLD.is_active THEN
    UPDATE device_sessions SET is_revoked = false WHERE member_id = NEW.id;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS restore_devices ON team_members;
CREATE TRIGGER restore_devices AFTER UPDATE ON team_members
  FOR EACH ROW EXECUTE FUNCTION restore_devices();
COMMIT;
