-- =============================================================
-- LD_CICI_Shop · 数据库结构（Supabase / PostgreSQL）
-- 23 张表 · 触发器 · 视图 · RLS
-- 执行顺序：0001_schema.sql → 0002_seed_catalog.sql → 0003_seed_products.sql
-- 说明：目录数据（品牌/分类/商品/规格/图片/促销）允许匿名只读；
--       订单、会员、客服等个人数据按 auth.uid() 隔离；
--       后台管理表仅允许 service_role 访问（service_role 绕过 RLS）。
-- =============================================================

create extension if not exists pgcrypto;

-- ---------- 枚举 ----------
create type order_status as enum ('pending_payment', 'paid', 'packing', 'shipped', 'completed', 'cancelled');
create type payment_status as enum ('pending', 'confirmed', 'rejected');
create type shipment_status as enum ('pending', 'dispatched', 'delivered');
create type support_channel as enum ('web', 'facebook', 'instagram', 'tiktok', 'telegram');
create type support_status as enum ('open', 'pending', 'closed');
create type social_platform as enum ('facebook', 'instagram', 'tiktok', 'telegram');
create type social_post_status as enum ('draft', 'pending_review', 'scheduled', 'published', 'failed', 'not_connected');
create type member_role as enum ('customer', 'admin');

-- ---------- 1. 品牌 ----------
create table brands (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  code text not null unique,
  name_en text not null,
  name_zh text not null,
  tagline text not null default '',
  country char(2) not null,
  founded int not null check (founded between 1800 and 2100),
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

-- ---------- 2. 分类 ----------
create table categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name_en text not null,
  name_zh text not null,
  level smallint not null check (level in (0, 1)),
  parent_id uuid references categories(id) on delete restrict,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  check ((level = 0 and parent_id is null) or (level = 1 and parent_id is not null))
);

-- ---------- 3. 商品 ----------
create table products (
  id uuid primary key default gen_random_uuid(),
  sku text not null unique,
  model text not null,
  series text not null default '',
  name_en text not null,
  name_zh text not null,
  brand_id uuid not null references brands(id) on delete restrict,
  category_id uuid not null references categories(id) on delete restrict,
  parent_category_id uuid not null references categories(id) on delete restrict,
  price bigint not null check (price >= 0),
  currency char(3) not null default 'MMK',
  size text not null default '',
  is_new boolean not null default false,
  is_featured boolean not null default false,
  is_bestseller boolean not null default false,
  rating numeric(2, 1) not null default 0 check (rating >= 0 and rating <= 5),
  review_count int not null default 0,
  view_count int not null default 0,
  description_zh text not null default '',
  description_en text not null default '',
  image text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index products_brand_idx on products (brand_id);
create index products_category_idx on products (category_id);
create index products_parent_idx on products (parent_category_id);

-- ---------- 4. 商品规格 ----------
create table product_variants (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  sku text not null unique,
  shade_code text,
  shade_name_en text,
  shade_name_zh text,
  shade_hex text check (shade_hex is null or shade_hex ~ '^#[0-9A-Fa-f]{6}$'),
  size_label text not null default '',
  volume_ml numeric(8, 2),
  stock int not null default 0 check (stock >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index product_variants_product_idx on product_variants (product_id);

-- ---------- 5. 商品图片 ----------
create table product_images (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  url text not null,
  alt text not null default '',
  kind text not null default 'illustration' check (kind in ('illustration', 'official')),
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  unique (product_id, url)
);

-- ---------- 6. 会员资料 ----------
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  full_name text not null default '',
  phone text not null default '',
  role member_role not null default 'customer',
  locale text not null default 'zh' check (locale in ('zh', 'en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------- 7. 收货地址 ----------
create table addresses (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references profiles(id) on delete cascade,
  recipient text not null,
  phone text not null,
  country text not null default 'Myanmar',
  city text not null,
  line1 text not null,
  note text not null default '',
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);
create index addresses_profile_idx on addresses (profile_id);

-- ---------- 8. 订单 ----------
create table orders (
  id uuid primary key default gen_random_uuid(),
  order_no text not null unique,
  profile_id uuid references profiles(id) on delete set null,
  customer_name text not null,
  customer_phone text not null,
  customer_country text not null default 'Myanmar',
  customer_city text not null,
  customer_address text not null,
  customer_note text not null default '',
  subtotal bigint not null check (subtotal >= 0),
  shipping_fee bigint not null default 0 check (shipping_fee >= 0),
  total bigint not null check (total >= 0),
  currency char(3) not null default 'MMK',
  status order_status not null default 'pending_payment',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index orders_profile_idx on orders (profile_id);
create index orders_status_idx on orders (status);
create index orders_created_idx on orders (created_at desc);

-- ---------- 9. 订单明细 ----------
create table order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders(id) on delete cascade,
  product_id uuid references products(id) on delete set null,
  variant_id uuid references product_variants(id) on delete set null,
  variant_sku text not null,
  name_zh text not null,
  name_en text not null,
  brand_zh text not null default '',
  brand_en text not null default '',
  shade_name_zh text,
  shade_name_en text,
  shade_hex text,
  size_label text not null default '',
  unit_price bigint not null check (unit_price >= 0),
  quantity int not null check (quantity > 0),
  line_total bigint not null check (line_total >= 0),
  created_at timestamptz not null default now(),
  unique (order_id, variant_sku)
);
create index order_items_order_idx on order_items (order_id);

-- ---------- 10. 订单状态历史 ----------
create table order_status_history (
  id bigserial primary key,
  order_id uuid not null references orders(id) on delete cascade,
  from_status order_status,
  to_status order_status not null,
  changed_by uuid references profiles(id) on delete set null,
  note text not null default '',
  created_at timestamptz not null default now()
);
create index order_status_history_order_idx on order_status_history (order_id);

-- ---------- 11. 收款记录（线下确认） ----------
create table payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders(id) on delete cascade,
  method text not null default 'manual_transfer' check (method in ('manual_transfer', 'cash_on_delivery', 'other')),
  amount bigint not null check (amount >= 0),
  currency char(3) not null default 'MMK',
  status payment_status not null default 'pending',
  reference text not null default '',
  confirmed_by uuid references profiles(id) on delete set null,
  confirmed_at timestamptz,
  created_at timestamptz not null default now()
);
create index payments_order_idx on payments (order_id);

-- ---------- 12. 发货记录 ----------
create table shipments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders(id) on delete cascade,
  carrier text not null default '',
  tracking_no text not null default '',
  status shipment_status not null default 'pending',
  shipped_at timestamptz,
  delivered_at timestamptz,
  created_at timestamptz not null default now()
);
create index shipments_order_idx on shipments (order_id);

-- ---------- 13. 促销活动 ----------
create table promotions (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title_zh text not null,
  title_en text not null,
  detail_zh text not null default '',
  detail_en text not null default '',
  kind text not null default 'bundle' check (kind in ('member_gift', 'gift_with_purchase', 'bundle', 'discount')),
  discount_percent int check (discount_percent is null or discount_percent between 0 and 100),
  min_spend bigint not null default 0 check (min_spend >= 0),
  starts_at timestamptz,
  ends_at timestamptz,
  is_active boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (starts_at is null or ends_at is null or ends_at > starts_at)
);

-- ---------- 14. 促销商品关联 ----------
create table promotion_products (
  promotion_id uuid not null references promotions(id) on delete cascade,
  product_id uuid not null references products(id) on delete cascade,
  primary key (promotion_id, product_id)
);

-- ---------- 15. 优惠券 ----------
create table coupons (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  promotion_id uuid references promotions(id) on delete set null,
  max_uses int not null default 1 check (max_uses > 0),
  used_count int not null default 0 check (used_count >= 0),
  expires_at timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  check (used_count <= max_uses)
);

-- ---------- 16. 会员积分流水 ----------
create table member_points_ledger (
  id bigserial primary key,
  profile_id uuid not null references profiles(id) on delete cascade,
  order_id uuid references orders(id) on delete set null,
  delta int not null,
  reason text not null default '',
  created_at timestamptz not null default now()
);
create index member_points_profile_idx on member_points_ledger (profile_id);

-- ---------- 17. 商品评价 ----------
create table product_reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products(id) on delete cascade,
  profile_id uuid not null references profiles(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  body text not null default '',
  is_published boolean not null default false,
  created_at timestamptz not null default now(),
  unique (product_id, profile_id)
);
create index product_reviews_product_idx on product_reviews (product_id);

-- ---------- 18. 客服会话 ----------
create table support_conversations (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references profiles(id) on delete set null,
  guest_key text not null default '',
  channel support_channel not null default 'web',
  status support_status not null default 'open',
  last_message_at timestamptz,
  created_at timestamptz not null default now()
);
create index support_conversations_profile_idx on support_conversations (profile_id);

-- ---------- 19. 客服消息 ----------
create table support_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references support_conversations(id) on delete cascade,
  sender text not null check (sender in ('customer', 'staff', 'system')),
  body text not null,
  created_at timestamptz not null default now()
);
create index support_messages_conversation_idx on support_messages (conversation_id);

-- ---------- 20. 自动化规则 ----------
create table automation_rules (
  id uuid primary key default gen_random_uuid(),
  key text not null unique,
  label_zh text not null,
  label_en text not null default '',
  description text not null default '',
  is_enabled boolean not null default true,
  config jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------- 21. 社交渠道授权 ----------
create table social_channels (
  id uuid primary key default gen_random_uuid(),
  platform social_platform not null unique,
  account_name text not null default '',
  external_id text not null default '',
  is_connected boolean not null default false,
  connected_at timestamptz,
  created_at timestamptz not null default now()
);

-- ---------- 22. 社交发布记录 ----------
create table social_posts (
  id uuid primary key default gen_random_uuid(),
  channel_id uuid references social_channels(id) on delete set null,
  product_id uuid references products(id) on delete set null,
  title text not null default '',
  body_zh text not null default '',
  body_en text not null default '',
  media_url text not null default '',
  status social_post_status not null default 'not_connected',
  scheduled_for timestamptz,
  published_at timestamptz,
  external_post_id text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index social_posts_channel_idx on social_posts (channel_id);

-- ---------- 23. AI 文案草稿 ----------
create table ai_copy_drafts (
  id uuid primary key default gen_random_uuid(),
  product_id uuid references products(id) on delete cascade,
  field text not null default 'description' check (field in ('name', 'description', 'social_post')),
  prompt text not null default '',
  output_zh text not null default '',
  output_en text not null default '',
  model text not null default '',
  status text not null default 'draft' check (status in ('draft', 'approved', 'rejected')),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index ai_copy_drafts_product_idx on ai_copy_drafts (product_id);

-- =============================================================
-- 触发器
-- =============================================================
create or replace function set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger trg_products_updated_at before update on products for each row execute function set_updated_at();
create trigger trg_product_variants_updated_at before update on product_variants for each row execute function set_updated_at();
create trigger trg_profiles_updated_at before update on profiles for each row execute function set_updated_at();
create trigger trg_orders_updated_at before update on orders for each row execute function set_updated_at();
create trigger trg_promotions_updated_at before update on promotions for each row execute function set_updated_at();
create trigger trg_automation_rules_updated_at before update on automation_rules for each row execute function set_updated_at();
create trigger trg_social_posts_updated_at before update on social_posts for each row execute function set_updated_at();

create or replace function log_order_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status is distinct from old.status then
    insert into order_status_history (order_id, from_status, to_status, changed_by, note)
    values (new.id, old.status, new.status, auth.uid(), '');
  end if;
  return new;
end;
$$;

create trigger trg_orders_status_history after update of status on orders for each row execute function log_order_status();

create or replace function check_order_total()
returns trigger
language plpgsql
as $$
begin
  if new.total <> new.subtotal + new.shipping_fee then
    raise exception 'order total (%) must equal subtotal (%) + shipping_fee (%)', new.total, new.subtotal, new.shipping_fee;
  end if;
  return new;
end;
$$;

create trigger trg_orders_total_check before insert or update of subtotal, shipping_fee, total on orders for each row execute function check_order_total();

create or replace function touch_conversation()
returns trigger
language plpgsql
as $$
begin
  update support_conversations set last_message_at = new.created_at where id = new.conversation_id;
  return new;
end;
$$;

create trigger trg_support_messages_touch after insert on support_messages for each row execute function touch_conversation();

-- =============================================================
-- 视图
-- =============================================================
create or replace view v_catalog_products as
select
  p.id,
  p.sku,
  p.model,
  p.series,
  p.name_zh,
  p.name_en,
  b.slug as brand_slug,
  b.name_zh as brand_name_zh,
  b.name_en as brand_name_en,
  c.slug as category_slug,
  pc.slug as parent_category_slug,
  p.price,
  p.currency,
  p.size,
  p.is_new,
  p.is_featured,
  p.is_bestseller,
  p.rating,
  p.review_count,
  p.view_count,
  p.image,
  p.is_active,
  coalesce(sum(v.stock) filter (where v.is_active), 0)::int as total_stock,
  count(v.id) filter (where v.is_active)::int as variant_count
from products p
join brands b on b.id = p.brand_id
join categories c on c.id = p.category_id
join categories pc on pc.id = p.parent_category_id
left join product_variants v on v.product_id = p.id
group by p.id, b.id, c.id, pc.id;

create or replace view v_order_summary as
select
  o.id,
  o.order_no,
  o.profile_id,
  o.customer_name,
  o.customer_phone,
  o.customer_city,
  o.subtotal,
  o.shipping_fee,
  o.total,
  o.currency,
  o.status,
  o.created_at,
  o.updated_at,
  count(oi.id)::int as line_count,
  coalesce(sum(oi.quantity), 0)::int as unit_count
from orders o
left join order_items oi on oi.order_id = o.id
group by o.id;

create or replace view v_category_product_counts as
select
  c.id,
  c.slug,
  c.name_zh,
  c.name_en,
  c.level,
  pc.slug as parent_slug,
  count(p.id) filter (where p.is_active)::int as product_count
from categories c
left join categories pc on pc.id = c.parent_id
left join products p on p.category_id = c.id or p.parent_category_id = c.id
group by c.id, pc.slug;

-- =============================================================
-- RLS 策略
-- =============================================================
alter table brands enable row level security;
alter table categories enable row level security;
alter table products enable row level security;
alter table product_variants enable row level security;
alter table product_images enable row level security;
alter table profiles enable row level security;
alter table addresses enable row level security;
alter table orders enable row level security;
alter table order_items enable row level security;
alter table order_status_history enable row level security;
alter table payments enable row level security;
alter table shipments enable row level security;
alter table promotions enable row level security;
alter table promotion_products enable row level security;
alter table coupons enable row level security;
alter table member_points_ledger enable row level security;
alter table product_reviews enable row level security;
alter table support_conversations enable row level security;
alter table support_messages enable row level security;
alter table automation_rules enable row level security;
alter table social_channels enable row level security;
alter table social_posts enable row level security;
alter table ai_copy_drafts enable row level security;

-- 目录数据：匿名只读（后台写入使用 service_role）
create policy brands_public_read on brands for select using (true);
create policy categories_public_read on categories for select using (true);
create policy products_public_read on products for select using (is_active);
create policy product_variants_public_read on product_variants for select using (is_active);
create policy product_images_public_read on product_images for select using (true);
create policy promotions_public_read on promotions for select using (is_active);
create policy promotion_products_public_read on promotion_products for select using (true);
create policy coupons_public_read on coupons for select using (is_active);

-- 会员资料：仅本人
create policy profiles_select_own on profiles for select using (auth.uid() = id);
create policy profiles_insert_own on profiles for insert with check (auth.uid() = id);
create policy profiles_update_own on profiles for update using (auth.uid() = id) with check (auth.uid() = id);

-- 地址：仅本人
create policy addresses_select_own on addresses for select using (auth.uid() = profile_id);
create policy addresses_insert_own on addresses for insert with check (auth.uid() = profile_id);
create policy addresses_update_own on addresses for update using (auth.uid() = profile_id) with check (auth.uid() = profile_id);
create policy addresses_delete_own on addresses for delete using (auth.uid() = profile_id);

-- 订单：仅本人（未登录访客的订单与查询由服务端 service_role 处理）
create policy orders_select_own on orders for select using (auth.uid() = profile_id);
create policy orders_insert_own on orders for insert with check (auth.uid() = profile_id);
create policy order_items_select_own on order_items for select
  using (exists (select 1 from orders o where o.id = order_items.order_id and o.profile_id = auth.uid()));
create policy order_status_history_select_own on order_status_history for select
  using (exists (select 1 from orders o where o.id = order_status_history.order_id and o.profile_id = auth.uid()));
create policy payments_select_own on payments for select
  using (exists (select 1 from orders o where o.id = payments.order_id and o.profile_id = auth.uid()));
create policy shipments_select_own on shipments for select
  using (exists (select 1 from orders o where o.id = shipments.order_id and o.profile_id = auth.uid()));

-- 积分流水：仅本人
create policy member_points_select_own on member_points_ledger for select using (auth.uid() = profile_id);

-- 评价：已发布评价公开可读；本人可写
create policy product_reviews_public_read on product_reviews for select using (is_published or auth.uid() = profile_id);
create policy product_reviews_insert_own on product_reviews for insert with check (auth.uid() = profile_id);
create policy product_reviews_update_own on product_reviews for update using (auth.uid() = profile_id) with check (auth.uid() = profile_id);

-- 客服：仅本人（访客会话由服务端 service_role 处理）
create policy support_conversations_select_own on support_conversations for select using (auth.uid() = profile_id);
create policy support_conversations_insert_own on support_conversations for insert with check (auth.uid() = profile_id);
create policy support_messages_select_own on support_messages for select
  using (exists (select 1 from support_conversations c where c.id = support_messages.conversation_id and c.profile_id = auth.uid()));
create policy support_messages_insert_own on support_messages for insert
  with check (
    sender = 'customer'
    and exists (select 1 from support_conversations c where c.id = support_messages.conversation_id and c.profile_id = auth.uid())
  );

-- 管理表（automation_rules / social_channels / social_posts / ai_copy_drafts）不建公开策略：
-- 匿名与普通登录用户均不可访问，仅 service_role 可读写。
