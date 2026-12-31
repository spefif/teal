-- ============================================================================
-- Teal by spefifjid — Consolidated Supabase Schema, RLS & Triggers (v4.2)
--
-- Safe to run on a brand-new project OR re-run on an existing v4.0/v4.1 project.
-- Everything is in ONE file — no separate patch script needed.
--
-- What this enforces at the database layer:
--   1. Server-enforced RBAC on every table (restock, void, pos, all_sales, cost)
--   2. Column-level protection of cost_price, total_cogs, total_profit, unit_cost
--      (direct REST queries cannot read costs; pull_shop_snapshot masks them to 0
--       unless my_can('cost') is true; stamp_sale_item_cost stamps real COGS on
--       attendant sales automatically on the server)
--   3. Single-use, email-locked invite codes + secure bind_my_member() for direct login
--   4. Server-enforced device revocation via x-teal-device-id header + Owner
--      set_device_revoked() (both Revoke & Restore in-app) + set_member_active()
--   5. Delta-ledger stock reconciliation via stock_movements with non-negative
--      products.quantity and oversell_deficit tracking for offline conflicts
-- ============================================================================

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Shops
CREATE TABLE IF NOT EXISTS public.shops (
  id             TEXT PRIMARY KEY,
  name           TEXT NOT NULL,
  currency_code  TEXT NOT NULL DEFAULT 'NGN',
  owner_auth_id  UUID REFERENCES auth.users(id),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Team Members
CREATE TABLE IF NOT EXISTS public.team_members (
  id                 TEXT PRIMARY KEY,
  shop_id            TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  auth_user_id       UUID REFERENCES auth.users(id),
  full_name          TEXT NOT NULL,
  email              TEXT NOT NULL,
  contact            TEXT NOT NULL DEFAULT '',
  invite_code        TEXT,
  role               TEXT NOT NULL CHECK (role IN ('OWNER', 'ADMIN', 'ATTENDANT')),
  can_view_cost      BOOLEAN NOT NULL DEFAULT FALSE,
  can_restock        BOOLEAN NOT NULL DEFAULT FALSE,
  can_view_reports   BOOLEAN NOT NULL DEFAULT FALSE,
  can_void_sales     BOOLEAN NOT NULL DEFAULT FALSE,
  can_manage_pos     BOOLEAN NOT NULL DEFAULT FALSE,
  can_view_all_sales BOOLEAN NOT NULL DEFAULT FALSE,
  is_active          BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (shop_id, email)
);

CREATE INDEX IF NOT EXISTS idx_team_members_email ON public.team_members (LOWER(email));
CREATE INDEX IF NOT EXISTS idx_team_members_auth  ON public.team_members (auth_user_id);
CREATE INDEX IF NOT EXISTS idx_team_members_code  ON public.team_members (invite_code);

-- 3. Logged-In Devices
CREATE TABLE IF NOT EXISTS public.device_sessions (
  id                        TEXT PRIMARY KEY,
  shop_id                   TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  member_id                 TEXT NOT NULL REFERENCES public.team_members(id) ON DELETE CASCADE,
  member_name               TEXT NOT NULL,
  member_role               TEXT NOT NULL,
  device_id                 TEXT NOT NULL,
  device_name               TEXT NOT NULL,
  platform                  TEXT NOT NULL,
  os_version                TEXT NOT NULL DEFAULT '',
  login_lat                 DOUBLE PRECISION,
  login_lng                 DOUBLE PRECISION,
  login_location_label      TEXT NOT NULL DEFAULT 'Location unavailable',
  last_open_lat             DOUBLE PRECISION,
  last_open_lng             DOUBLE PRECISION,
  last_open_location_label  TEXT NOT NULL DEFAULT 'Location unavailable',
  logged_in_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_opened_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_active                 BOOLEAN NOT NULL DEFAULT TRUE,
  is_revoked                BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (shop_id, member_id, device_id)
);

CREATE INDEX IF NOT EXISTS idx_device_sessions_shop ON public.device_sessions (shop_id, last_opened_at DESC);

-- 4. App Open & Login Location Audit Trail
CREATE TABLE IF NOT EXISTS public.app_open_logs (
  id              TEXT PRIMARY KEY,
  shop_id         TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  member_id       TEXT NOT NULL REFERENCES public.team_members(id) ON DELETE CASCADE,
  member_name     TEXT NOT NULL,
  member_role     TEXT NOT NULL,
  device_id       TEXT NOT NULL,
  device_name     TEXT NOT NULL,
  platform        TEXT NOT NULL DEFAULT '',
  event_type      TEXT NOT NULL CHECK (event_type IN ('LOGIN', 'APP_OPEN')),
  lat             DOUBLE PRECISION,
  lng             DOUBLE PRECISION,
  accuracy_meters DOUBLE PRECISION,
  location_label  TEXT NOT NULL DEFAULT 'Location unavailable',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_app_open_logs_shop ON public.app_open_logs (shop_id, created_at DESC);

-- 5. Suppliers
CREATE TABLE IF NOT EXISTS public.suppliers (
  id            TEXT PRIMARY KEY,
  shop_id       TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  name          TEXT NOT NULL,
  contact_phone TEXT NOT NULL DEFAULT '',
  email         TEXT NOT NULL DEFAULT '',
  notes         TEXT NOT NULL DEFAULT '',
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 6. Products (non-negative quantity + oversell_deficit audit column)
CREATE TABLE IF NOT EXISTS public.products (
  id                  TEXT PRIMARY KEY,
  shop_id             TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  name                TEXT NOT NULL,
  sku                 TEXT NOT NULL DEFAULT '',
  barcode             TEXT NOT NULL DEFAULT '',
  category            TEXT NOT NULL DEFAULT 'General',
  unit_label          TEXT NOT NULL DEFAULT 'piece',
  cost_price          DOUBLE PRECISION NOT NULL DEFAULT 0,
  selling_price       DOUBLE PRECISION NOT NULL DEFAULT 0,
  quantity            DOUBLE PRECISION NOT NULL DEFAULT 0,
  oversell_deficit    DOUBLE PRECISION NOT NULL DEFAULT 0,
  low_stock_threshold DOUBLE PRECISION NOT NULL DEFAULT 5,
  supplier_id         TEXT REFERENCES public.suppliers(id),
  supplier_name       TEXT NOT NULL DEFAULT '',
  last_restocked_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_archived         BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Safe upgrade if upgrading an existing v4.0/v4.1 table
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS oversell_deficit DOUBLE PRECISION NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS idx_products_shop ON public.products (shop_id);

-- 7. Sales
CREATE TABLE IF NOT EXISTS public.sales (
  id               TEXT PRIMARY KEY,
  shop_id          TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  receipt_no       TEXT NOT NULL,
  recorded_by_id   TEXT REFERENCES public.team_members(id),
  recorded_by_name TEXT NOT NULL DEFAULT '',
  total_revenue    DOUBLE PRECISION NOT NULL DEFAULT 0,
  total_cogs       DOUBLE PRECISION NOT NULL DEFAULT 0,
  total_profit     DOUBLE PRECISION NOT NULL DEFAULT 0,
  payment_method   TEXT NOT NULL DEFAULT 'Cash',
  discount_amount  DOUBLE PRECISION NOT NULL DEFAULT 0,
  customer_name    TEXT NOT NULL DEFAULT '',
  is_voided        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sales_shop_created ON public.sales (shop_id, created_at DESC);

-- 8. Sale Line Items
CREATE TABLE IF NOT EXISTS public.sale_items (
  id            TEXT PRIMARY KEY,
  shop_id       TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  sale_id       TEXT NOT NULL REFERENCES public.sales(id) ON DELETE CASCADE,
  product_id    TEXT NOT NULL,
  product_name  TEXT NOT NULL,
  unit_label    TEXT NOT NULL,
  quantity_sold DOUBLE PRECISION NOT NULL,
  unit_cost     DOUBLE PRECISION NOT NULL DEFAULT 0,
  unit_price    DOUBLE PRECISION NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_sale_items_sale ON public.sale_items (sale_id);

-- 9. Purchase Orders
CREATE TABLE IF NOT EXISTS public.purchase_orders (
  id            TEXT PRIMARY KEY,
  shop_id       TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  supplier_id   TEXT NOT NULL,
  supplier_name TEXT NOT NULL,
  product_id    TEXT NOT NULL,
  product_name  TEXT NOT NULL,
  unit_label    TEXT NOT NULL,
  qty_ordered   DOUBLE PRECISION NOT NULL,
  unit_cost     DOUBLE PRECISION NOT NULL DEFAULT 0,
  status        TEXT NOT NULL DEFAULT 'PENDING',
  eta_label     TEXT NOT NULL DEFAULT 'TBD',
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. Stock Movements (append-only delta ledger)
CREATE TABLE IF NOT EXISTS public.stock_movements (
  id         TEXT PRIMARY KEY,
  shop_id    TEXT NOT NULL REFERENCES public.shops(id) ON DELETE CASCADE,
  product_id TEXT NOT NULL,
  actor_id   TEXT,
  delta_qty  DOUBLE PRECISION NOT NULL,
  reason     TEXT NOT NULL,
  ref_id     TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_movements_shop_prod ON public.stock_movements (shop_id, product_id);

-- ============================================================================
-- Helper functions for identity, RBAC & server-enforced device revocation
-- ============================================================================

CREATE OR REPLACE FUNCTION public.current_device_id()
RETURNS TEXT
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NULLIF(
    TRIM(COALESCE(current_setting('request.headers', true)::jsonb ->> 'x-teal-device-id', '')),
    ''
  );
$$;

-- Active member lookup BEFORE device-revocation filtering (used by auth & snapshot check)
CREATE OR REPLACE FUNCTION public.my_raw_member()
RETURNS public.team_members
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT *
  FROM public.team_members
  WHERE is_active = TRUE
    AND (
      auth_user_id = auth.uid()
      OR (
        auth_user_id IS NULL
        AND LOWER(email) = LOWER(COALESCE(auth.jwt() ->> 'email', ''))
      )
    )
  ORDER BY auth_user_id NULLS LAST
  LIMIT 1;
$$;

-- Active member lookup WITH server-side device revocation check.
-- If the request's x-teal-device-id header matches a revoked device_session,
-- this returns NULL so EVERY operational RLS policy blocks access immediately.
CREATE OR REPLACE FUNCTION public.my_member()
RETURNS public.team_members
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT m.*
  FROM public.my_raw_member() m
  WHERE m.id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1
      FROM public.device_sessions ds
      WHERE ds.shop_id = m.shop_id
        AND ds.member_id = m.id
        AND ds.device_id = public.current_device_id()
        AND ds.is_revoked = TRUE
    );
$$;

CREATE OR REPLACE FUNCTION public.my_shop_id()
RETURNS TEXT
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (public.my_member()).shop_id;
$$;

CREATE OR REPLACE FUNCTION public.my_role()
RETURNS TEXT
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT (public.my_member()).role;
$$;

CREATE OR REPLACE FUNCTION public.my_can(p TEXT)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    (
      SELECT m.role = 'OWNER' OR CASE p
        WHEN 'cost'      THEN m.can_view_cost
        WHEN 'restock'   THEN m.can_restock
        WHEN 'reports'   THEN m.can_view_reports
        WHEN 'void'      THEN m.can_void_sales
        WHEN 'pos'       THEN m.can_manage_pos
        WHEN 'all_sales' THEN m.can_view_all_sales
        ELSE FALSE
      END
      FROM public.my_member() m
    ),
    FALSE
  );
$$;

-- ============================================================================
-- Auth, Workspace, Device & Snapshot RPCs (SECURITY DEFINER)
-- ============================================================================

-- 1. Bind pre-invited member by verified email (or return existing bound member + shop)
CREATE OR REPLACE FUNCTION public.bind_my_member()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mem  public.team_members%ROWTYPE;
  v_shop public.shops%ROWTYPE;
  v_email TEXT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_email := LOWER(COALESCE(auth.jwt() ->> 'email', ''));

  SELECT * INTO v_mem
  FROM public.team_members
  WHERE is_active = TRUE
    AND (
      auth_user_id = auth.uid()
      OR (auth_user_id IS NULL AND v_email <> '' AND LOWER(email) = v_email)
    )
  ORDER BY auth_user_id NULLS LAST
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  IF v_mem.auth_user_id IS NULL THEN
    UPDATE public.team_members
    SET auth_user_id = auth.uid(),
        invite_code = NULL,
        updated_at = NOW()
    WHERE id = v_mem.id
    RETURNING * INTO v_mem;
  END IF;

  SELECT * INTO v_shop FROM public.shops WHERE id = v_mem.shop_id;

  RETURN jsonb_build_object(
    'shop', to_jsonb(v_shop),
    'member', to_jsonb(v_mem)
  );
END;
$$;

-- 2. Single-use, email-matched invite code claim
CREATE OR REPLACE FUNCTION public.claim_invite_code(p_invite_code TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mem public.team_members%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  UPDATE public.team_members
  SET auth_user_id = auth.uid(),
      invite_code = NULL,
      updated_at = NOW()
  WHERE UPPER(invite_code) = UPPER(TRIM(p_invite_code))
    AND is_active = TRUE
    AND auth_user_id IS NULL
    AND LOWER(email) = LOWER(COALESCE(auth.jwt() ->> 'email', ''))
  RETURNING * INTO v_mem;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'member', to_jsonb(v_mem),
    'shop', (SELECT to_jsonb(s) FROM public.shops s WHERE s.id = v_mem.shop_id)
  );
END;
$$;

-- 3. Create brand-new shop workspace atomically as Owner
CREATE OR REPLACE FUNCTION public.create_shop_workspace(
  p_shop_id TEXT,
  p_shop_name TEXT,
  p_currency_code TEXT,
  p_member_id TEXT,
  p_owner_name TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_email TEXT;
  v_shop  public.shops%ROWTYPE;
  v_mem   public.team_members%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  v_email := LOWER(COALESCE(auth.jwt() ->> 'email', ''));

  INSERT INTO public.shops (id, name, currency_code, owner_auth_id)
  VALUES (p_shop_id, TRIM(p_shop_name), COALESCE(p_currency_code, 'NGN'), auth.uid())
  RETURNING * INTO v_shop;

  INSERT INTO public.team_members (
    id, shop_id, auth_user_id, full_name, email, role,
    can_view_cost, can_restock, can_view_reports,
    can_void_sales, can_manage_pos, can_view_all_sales
  )
  VALUES (
    p_member_id, v_shop.id, auth.uid(), TRIM(p_owner_name), v_email, 'OWNER',
    TRUE, TRUE, TRUE, TRUE, TRUE, TRUE
  )
  RETURNING * INTO v_mem;

  RETURN jsonb_build_object(
    'shop', to_jsonb(v_shop),
    'member', to_jsonb(v_mem)
  );
END;
$$;

-- 4. Owner-only: Revoke OR Restore any device right from the app
CREATE OR REPLACE FUNCTION public.set_device_revoked(
  p_session_id TEXT,
  p_revoked BOOLEAN
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_me public.team_members%ROWTYPE;
BEGIN
  SELECT * INTO v_me FROM public.my_member();
  IF v_me.id IS NULL OR v_me.role <> 'OWNER' THEN
    RAISE EXCEPTION 'Owner role required';
  END IF;

  UPDATE public.device_sessions
  SET is_revoked = p_revoked,
      is_active = CASE WHEN p_revoked THEN FALSE ELSE is_active END
  WHERE id = p_session_id
    AND shop_id = v_me.shop_id;

  RETURN FOUND;
END;
$$;

-- 5. Owner-only: Deactivate OR Reactivate a staff member (deactivating also revokes all devices)
CREATE OR REPLACE FUNCTION public.set_member_active(
  p_member_id TEXT,
  p_active BOOLEAN
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_me public.team_members%ROWTYPE;
BEGIN
  SELECT * INTO v_me FROM public.my_member();
  IF v_me.id IS NULL OR v_me.role <> 'OWNER' THEN
    RAISE EXCEPTION 'Owner role required';
  END IF;
  IF p_member_id = v_me.id THEN
    RAISE EXCEPTION 'Owner cannot deactivate their own account';
  END IF;

  UPDATE public.team_members
  SET is_active = p_active,
      updated_at = NOW()
  WHERE id = p_member_id
    AND shop_id = v_me.shop_id
    AND role <> 'OWNER';

  IF NOT FOUND THEN
    RETURN FALSE;
  END IF;

  IF NOT p_active THEN
    UPDATE public.device_sessions
    SET is_revoked = TRUE,
        is_active = FALSE
    WHERE shop_id = v_me.shop_id
      AND member_id = p_member_id;
  END IF;

  RETURN TRUE;
END;
$$;

-- 6. Single-call Snapshot Pull with Server-Side Cost Masking & Revocation Check
CREATE OR REPLACE FUNCTION public.pull_shop_snapshot(p_device_id TEXT DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_raw       public.team_members%ROWTYPE;
  v_dev_id    TEXT;
  v_revoked   BOOLEAN := FALSE;
  v_can_cost  BOOLEAN := FALSE;
  v_can_all   BOOLEAN := FALSE;
  v_is_boss   BOOLEAN := FALSE;
  v_shop      JSONB;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_raw FROM public.my_raw_member();
  IF v_raw.id IS NULL THEN
    RETURN jsonb_build_object('deactivated', TRUE, 'revoked', FALSE);
  END IF;

  v_dev_id := COALESCE(NULLIF(TRIM(p_device_id), ''), public.current_device_id());
  IF v_dev_id IS NOT NULL THEN
    SELECT EXISTS(
      SELECT 1 FROM public.device_sessions ds
      WHERE ds.shop_id = v_raw.shop_id
        AND ds.member_id = v_raw.id
        AND ds.device_id = v_dev_id
        AND ds.is_revoked = TRUE
    ) INTO v_revoked;
  END IF;

  IF v_revoked THEN
    RETURN jsonb_build_object('revoked', TRUE, 'deactivated', FALSE);
  END IF;

  v_can_cost := (v_raw.role = 'OWNER' OR v_raw.can_view_cost);
  v_can_all  := (v_raw.role = 'OWNER' OR v_raw.can_view_all_sales);
  v_is_boss  := (v_raw.role IN ('OWNER', 'ADMIN'));

  SELECT to_jsonb(s) INTO v_shop FROM public.shops s WHERE s.id = v_raw.shop_id;

  RETURN jsonb_build_object(
    'revoked', FALSE,
    'deactivated', FALSE,
    'shop', v_shop,
    'team_members', COALESCE(
      (
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.role DESC, t.full_name ASC)
        FROM public.team_members t
        WHERE t.shop_id = v_raw.shop_id
          AND (v_is_boss OR t.id = v_raw.id)
      ),
      '[]'::jsonb
    ),
    'suppliers', COALESCE(
      (
        SELECT jsonb_agg(to_jsonb(sup) ORDER BY sup.name ASC)
        FROM public.suppliers sup
        WHERE sup.shop_id = v_raw.shop_id
      ),
      '[]'::jsonb
    ),
    'products', COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', p.id,
            'shop_id', p.shop_id,
            'name', p.name,
            'sku', p.sku,
            'barcode', p.barcode,
            'category', p.category,
            'unit_label', p.unit_label,
            'cost_price', CASE WHEN v_can_cost THEN p.cost_price ELSE 0 END,
            'selling_price', p.selling_price,
            'quantity', p.quantity,
            'oversell_deficit', p.oversell_deficit,
            'low_stock_threshold', p.low_stock_threshold,
            'supplier_id', p.supplier_id,
            'supplier_name', p.supplier_name,
            'last_restocked_at', p.last_restocked_at,
            'is_archived', p.is_archived
          )
          ORDER BY p.updated_at DESC
        )
        FROM public.products p
        WHERE p.shop_id = v_raw.shop_id
      ),
      '[]'::jsonb
    ),
    'sales', COALESCE(
      (
        SELECT jsonb_agg(s_obj ORDER BY s_created DESC)
        FROM (
          SELECT
            s.created_at AS s_created,
            jsonb_build_object(
              'id', s.id,
              'shop_id', s.shop_id,
              'receipt_no', s.receipt_no,
              'recorded_by_id', s.recorded_by_id,
              'recorded_by_name', s.recorded_by_name,
              'total_revenue', s.total_revenue,
              'total_cogs', CASE WHEN v_can_cost THEN s.total_cogs ELSE 0 END,
              'total_profit', CASE WHEN v_can_cost THEN s.total_profit ELSE 0 END,
              'payment_method', s.payment_method,
              'discount_amount', s.discount_amount,
              'customer_name', s.customer_name,
              'is_voided', s.is_voided,
              'created_at', s.created_at,
              'sale_items', COALESCE(
                (
                  SELECT jsonb_agg(
                    jsonb_build_object(
                      'id', si.id,
                      'sale_id', si.sale_id,
                      'product_id', si.product_id,
                      'product_name', si.product_name,
                      'unit_label', si.unit_label,
                      'quantity_sold', si.quantity_sold,
                      'unit_cost', CASE WHEN v_can_cost THEN si.unit_cost ELSE 0 END,
                      'unit_price', si.unit_price
                    )
                  )
                  FROM public.sale_items si
                  WHERE si.sale_id = s.id
                ),
                '[]'::jsonb
              )
            ) AS s_obj
          FROM public.sales s
          WHERE s.shop_id = v_raw.shop_id
            AND (v_can_all OR s.recorded_by_id = v_raw.id)
          ORDER BY s.created_at DESC
          LIMIT 250
        ) sub
      ),
      '[]'::jsonb
    ),
    'purchase_orders', COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', po.id,
            'shop_id', po.shop_id,
            'supplier_id', po.supplier_id,
            'supplier_name', po.supplier_name,
            'product_id', po.product_id,
            'product_name', po.product_name,
            'unit_label', po.unit_label,
            'qty_ordered', po.qty_ordered,
            'unit_cost', CASE WHEN v_can_cost THEN po.unit_cost ELSE 0 END,
            'status', po.status,
            'eta_label', po.eta_label,
            'created_at', po.created_at
          )
          ORDER BY po.created_at DESC
        )
        FROM public.purchase_orders po
        WHERE po.shop_id = v_raw.shop_id
      ),
      '[]'::jsonb
    ),
    'device_sessions', COALESCE(
      (
        SELECT jsonb_agg(to_jsonb(ds) ORDER BY ds.last_opened_at DESC)
        FROM public.device_sessions ds
        WHERE ds.shop_id = v_raw.shop_id
          AND (v_is_boss OR ds.member_id = v_raw.id)
      ),
      '[]'::jsonb
    ),
    'app_open_logs', COALESCE(
      (
        SELECT jsonb_agg(l_obj ORDER BY l_created DESC)
        FROM (
          SELECT l.created_at AS l_created, to_jsonb(l) AS l_obj
          FROM public.app_open_logs l
          WHERE l.shop_id = v_raw.shop_id
            AND (v_is_boss OR l.member_id = v_raw.id)
          ORDER BY l.created_at DESC
          LIMIT 120
        ) lsub
      ),
      '[]'::jsonb
    )
  );
END;
$$;

-- ============================================================================
-- Triggers (SECURITY DEFINER so column-level REVOKE SELECT never breaks them)
-- ============================================================================

-- Guard device revocation changes (only Owner can change is_revoked)
CREATE OR REPLACE FUNCTION public.guard_revoke()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND public.my_role() IS DISTINCT FROM 'OWNER' THEN
    IF TG_OP = 'INSERT' THEN
      NEW.is_revoked := FALSE;
    ELSE
      NEW.is_revoked := OLD.is_revoked;
    END IF;
  END IF;
  IF NEW.is_revoked THEN
    NEW.is_active := FALSE;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS guard_revoke ON public.device_sessions;
CREATE TRIGGER guard_revoke
  BEFORE INSERT OR UPDATE ON public.device_sessions
  FOR EACH ROW EXECUTE FUNCTION public.guard_revoke();

-- Lock sales updates to is_voided only (except server COGS rollup trigger)
CREATE OR REPLACE FUNCTION public.void_only()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_voided BOOLEAN;
BEGIN
  IF current_setting('teal.sale_recalc', true) = '1' THEN
    RETURN NEW;
  END IF;
  v_voided := OLD.is_voided OR NEW.is_voided;
  NEW := OLD;
  NEW.is_voided := v_voided;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS void_only ON public.sales;
CREATE TRIGGER void_only
  BEFORE UPDATE ON public.sales
  FOR EACH ROW EXECUTE FUNCTION public.void_only();

-- Stamp real server cost_price onto sale_items & recompute sales COGS/profit
-- (so Attendants who never receive cost_price still produce accurate Owner profits!)
CREATE OR REPLACE FUNCTION public.stamp_sale_item_cost()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cost  DOUBLE PRECISION;
  v_cogs  DOUBLE PRECISION;
  v_rev   DOUBLE PRECISION;
BEGIN
  IF TG_WHEN = 'BEFORE' THEN
    SELECT p.cost_price INTO v_cost
    FROM public.products p
    WHERE p.id = NEW.product_id AND p.shop_id = NEW.shop_id;
    IF v_cost IS NOT NULL THEN
      NEW.unit_cost := v_cost;
    END IF;
    RETURN NEW;
  END IF;

  SELECT COALESCE(SUM(si.quantity_sold * si.unit_cost), 0) INTO v_cogs
  FROM public.sale_items si
  WHERE si.sale_id = NEW.sale_id AND si.shop_id = NEW.shop_id;

  SELECT s.total_revenue INTO v_rev
  FROM public.sales s
  WHERE s.id = NEW.sale_id AND s.shop_id = NEW.shop_id;

  PERFORM set_config('teal.sale_recalc', '1', true);
  UPDATE public.sales
  SET total_cogs = v_cogs,
      total_profit = COALESCE(v_rev, 0) - v_cogs
  WHERE id = NEW.sale_id AND shop_id = NEW.shop_id;
  PERFORM set_config('teal.sale_recalc', '', true);

  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS stamp_item_cost_before ON public.sale_items;
DROP TRIGGER IF EXISTS stamp_item_cost_after  ON public.sale_items;
CREATE TRIGGER stamp_item_cost_before
  BEFORE INSERT ON public.sale_items
  FOR EACH ROW EXECUTE FUNCTION public.stamp_sale_item_cost();
CREATE TRIGGER stamp_item_cost_after
  AFTER INSERT ON public.sale_items
  FOR EACH ROW EXECUTE FUNCTION public.stamp_sale_item_cost();

-- Server owns stock quantity & protects cost_price on product updates
CREATE OR REPLACE FUNCTION public.lock_qty()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND current_setting('teal.stock', true) IS DISTINCT FROM '1' THEN
    IF TG_OP = 'INSERT' THEN
      NEW.quantity := 0;
      NEW.oversell_deficit := 0;
    ELSE
      NEW.quantity := OLD.quantity;
      NEW.oversell_deficit := OLD.oversell_deficit;
      IF NOT public.my_can('cost') THEN
        NEW.cost_price := OLD.cost_price;
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS lock_qty ON public.products;
CREATE TRIGGER lock_qty
  BEFORE INSERT OR UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.lock_qty();

-- Append-only delta ledger reconciliation:
--   * Prevents duplicate VOID restorations
--   * Computes exact net sum from stock_movements
--   * Clamps products.quantity >= 0 and records any offline oversell in oversell_deficit
CREATE OR REPLACE FUNCTION public.apply_move()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_net DOUBLE PRECISION;
BEGIN
  IF TG_WHEN = 'BEFORE' THEN
    IF NEW.reason = 'VOID' AND EXISTS (
      SELECT 1 FROM public.stock_movements
      WHERE shop_id = NEW.shop_id
        AND reason = 'VOID'
        AND ref_id = NEW.ref_id
        AND product_id = NEW.product_id
    ) THEN
      RETURN NULL;
    END IF;
    RETURN NEW;
  END IF;

  SELECT COALESCE(SUM(delta_qty), 0) INTO v_net
  FROM public.stock_movements
  WHERE shop_id = NEW.shop_id
    AND product_id = NEW.product_id;

  PERFORM set_config('teal.stock', '1', true);
  UPDATE public.products
  SET quantity = GREATEST(0, v_net),
      oversell_deficit = GREATEST(0, -v_net),
      updated_at = NOW(),
      last_restocked_at = CASE WHEN NEW.reason = 'RESTOCK_PO' THEN NOW() ELSE last_restocked_at END
  WHERE id = NEW.product_id
    AND shop_id = NEW.shop_id;
  PERFORM set_config('teal.stock', '', true);

  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS check_move ON public.stock_movements;
DROP TRIGGER IF EXISTS apply_move ON public.stock_movements;
CREATE TRIGGER check_move
  BEFORE INSERT ON public.stock_movements
  FOR EACH ROW EXECUTE FUNCTION public.apply_move();
CREATE TRIGGER apply_move
  AFTER INSERT ON public.stock_movements
  FOR EACH ROW EXECUTE FUNCTION public.apply_move();

-- ============================================================================
-- Row Level Security Policies
-- ============================================================================

ALTER TABLE public.shops            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_members     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.device_sessions  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_open_logs    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.suppliers        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_items       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchase_orders  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_movements  ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE r RECORD;
BEGIN
  FOR r IN (
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename IN (
        'shops','team_members','device_sessions','app_open_logs',
        'suppliers','products','sales','sale_items','purchase_orders','stock_movements'
      )
  ) LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I', r.policyname, r.schemaname, r.tablename);
  END LOOP;
END $$;

-- Shops
CREATE POLICY shops_select ON public.shops
  FOR SELECT USING (id = public.my_shop_id());
CREATE POLICY shops_update ON public.shops
  FOR UPDATE USING (id = public.my_shop_id() AND public.my_role() = 'OWNER')
  WITH CHECK (id = public.my_shop_id() AND public.my_role() = 'OWNER');

-- Team Members (Owner-only INSERT & UPDATE; staff read only their own or shop directory)
CREATE POLICY team_select ON public.team_members
  FOR SELECT USING (
    shop_id = public.my_shop_id()
    OR auth_user_id = auth.uid()
    OR (auth_user_id IS NULL AND LOWER(email) = LOWER(COALESCE(auth.jwt() ->> 'email', '')))
  );
CREATE POLICY team_insert ON public.team_members
  FOR INSERT WITH CHECK (shop_id = public.my_shop_id() AND public.my_role() = 'OWNER');
CREATE POLICY team_update ON public.team_members
  FOR UPDATE USING (shop_id = public.my_shop_id() AND public.my_role() = 'OWNER')
  WITH CHECK (shop_id = public.my_shop_id() AND public.my_role() = 'OWNER');

-- Device Sessions (fixed to check member_id = (my_member()).id so unbound rows never fail)
CREATE POLICY device_select ON public.device_sessions
  FOR SELECT USING (
    shop_id = public.my_shop_id()
    AND (public.my_role() IN ('OWNER', 'ADMIN') OR member_id = (public.my_member()).id)
  );
CREATE POLICY device_insert ON public.device_sessions
  FOR INSERT WITH CHECK (
    shop_id = public.my_shop_id()
    AND (member_id = (public.my_member()).id OR public.my_role() = 'OWNER')
  );
CREATE POLICY device_update ON public.device_sessions
  FOR UPDATE USING (
    shop_id = public.my_shop_id()
    AND (member_id = (public.my_member()).id OR public.my_role() = 'OWNER')
  );

-- App Open Logs
CREATE POLICY open_logs_select ON public.app_open_logs
  FOR SELECT USING (
    shop_id = public.my_shop_id()
    AND (public.my_role() IN ('OWNER', 'ADMIN') OR member_id = (public.my_member()).id)
  );
CREATE POLICY open_logs_insert ON public.app_open_logs
  FOR INSERT WITH CHECK (
    shop_id = public.my_shop_id()
    AND member_id = (public.my_member()).id
  );

-- Products, Suppliers, Purchase Orders (permission-enforced writes)
DO $$
DECLARE t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['products','suppliers','purchase_orders'] LOOP
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR SELECT USING (shop_id = public.my_shop_id())',
      t || '_read', t
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR INSERT WITH CHECK (shop_id = public.my_shop_id() AND (public.my_can(''restock'') OR public.my_can(''pos'')))',
      t || '_add', t
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR UPDATE USING (shop_id = public.my_shop_id() AND (public.my_can(''restock'') OR public.my_can(''pos'')))',
      t || '_edit', t
    );
  END LOOP;
END $$;

-- Sales & Sale Items
CREATE POLICY sales_read ON public.sales
  FOR SELECT USING (
    shop_id = public.my_shop_id()
    AND (recorded_by_id = (public.my_member()).id OR public.my_can('all_sales'))
  );
CREATE POLICY sales_add ON public.sales
  FOR INSERT WITH CHECK (
    shop_id = public.my_shop_id()
    AND (recorded_by_id = (public.my_member()).id OR public.my_can('void'))
  );
CREATE POLICY sales_void ON public.sales
  FOR UPDATE USING (shop_id = public.my_shop_id() AND public.my_can('void'));

CREATE POLICY items_read ON public.sale_items
  FOR SELECT USING (
    shop_id = public.my_shop_id()
    AND EXISTS (SELECT 1 FROM public.sales s WHERE s.id = sale_id)
  );
CREATE POLICY items_add ON public.sale_items
  FOR INSERT WITH CHECK (
    shop_id = public.my_shop_id()
    AND EXISTS (SELECT 1 FROM public.sales s WHERE s.id = sale_id AND s.shop_id = public.my_shop_id())
  );

-- Stock Movements
CREATE POLICY moves_read ON public.stock_movements
  FOR SELECT USING (shop_id = public.my_shop_id());
CREATE POLICY moves_add ON public.stock_movements
  FOR INSERT WITH CHECK (
    shop_id = public.my_shop_id()
    AND (
      public.my_can('restock')
      OR (reason = 'SALE' AND delta_qty < 0)
      OR (reason = 'VOID' AND public.my_can('void'))
      OR (reason = 'RESTOCK_PO' AND public.my_can('pos'))
    )
  );

-- ============================================================================
-- Column-Level Security: block direct REST SELECT on cost/profit columns!
-- Clients read masked/unmasked rows via pull_shop_snapshot() RPC.
-- ============================================================================

REVOKE SELECT ON public.products        FROM authenticated, anon;
REVOKE SELECT ON public.sales           FROM authenticated, anon;
REVOKE SELECT ON public.sale_items      FROM authenticated, anon;
REVOKE SELECT ON public.purchase_orders FROM authenticated, anon;

GRANT SELECT (
  id, shop_id, name, sku, barcode, category, unit_label,
  selling_price, quantity, oversell_deficit, low_stock_threshold,
  supplier_id, supplier_name, last_restocked_at, is_archived, updated_at
) ON public.products TO authenticated;

GRANT SELECT (
  id, shop_id, receipt_no, recorded_by_id, recorded_by_name,
  total_revenue, payment_method, discount_amount, customer_name,
  is_voided, created_at
) ON public.sales TO authenticated;

GRANT SELECT (
  id, shop_id, sale_id, product_id, product_name,
  unit_label, quantity_sold, unit_price
) ON public.sale_items TO authenticated;

GRANT SELECT (
  id, shop_id, supplier_id, supplier_name, product_id, product_name,
  unit_label, qty_ordered, status, eta_label, created_at
) ON public.purchase_orders TO authenticated;

GRANT INSERT, UPDATE ON public.products, public.sales, public.sale_items, public.purchase_orders TO authenticated;

GRANT EXECUTE ON FUNCTION
  public.bind_my_member(),
  public.claim_invite_code(TEXT),
  public.create_shop_workspace(TEXT, TEXT, TEXT, TEXT, TEXT),
  public.pull_shop_snapshot(TEXT),
  public.set_device_revoked(TEXT, BOOLEAN),
  public.set_member_active(TEXT, BOOLEAN)
TO authenticated;

COMMIT;
