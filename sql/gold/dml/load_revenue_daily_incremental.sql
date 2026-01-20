-- Gold (OBT) incremental load: upsert new/changed (order_id, sku_id)
-- Watermark is based on source insert timestamps already present in gold.

with watermark as (
  select
    coalesce(max(sales_insert_timestamp_utc), '1900-01-01'::timestamp_ntz) as max_sales_ts,
    coalesce(max(product_insert_timestamp_utc), '1900-01-01'::timestamp_ntz) as max_product_ts
  from gold.revenue_obt
),
sales_latest as (
  select *
  from (
    select
      s.order_id,
      s.sku_id,
      s.orderdate_utc,
      s.sales as units,
      s.insert_timestamp_utc as sales_insert_timestamp_utc,
      row_number() over (
        partition by s.order_id, s.sku_id
        order by s.insert_timestamp_utc desc
      ) as rn
    from bronze.sales_bronze s
    cross join watermark w
    where s.order_id is not null
      and s.sku_id is not null
      and s.insert_timestamp_utc >= w.max_sales_ts
  ) x
  where x.rn = 1
),
product_latest as (
  select *
  from (
    select
      p.sku_id,
      p.sku_description,
      p.price,
      p.insert_timestamp_utc as product_insert_timestamp_utc,
      row_number() over (
        partition by p.sku_id
        order by p.insert_timestamp_utc desc
      ) as rn
    from bronze.product_bronze p
    cross join watermark w
    where p.sku_id is not null
      and p.insert_timestamp_utc >= w.max_product_ts
  ) x
  where x.rn = 1
),
delta_keys as (
  -- impacted keys:
  -- 1) any (order_id, sku_id) with new/updated sales rows
  -- 2) any (order_id, sku_id) whose sku_id has new/updated product rows
  select distinct order_id, sku_id from sales_latest
  union
  select distinct g.order_id, g.sku_id
  from gold.revenue_obt g
  join product_latest p on p.sku_id = g.sku_id
),
sales_for_delta as (
  -- recompute sales_latest for impacted keys (not just >= watermark) to ensure correctness
  select *
  from (
    select
      s.order_id,
      s.sku_id,
      s.orderdate_utc,
      s.sales as units,
      s.insert_timestamp_utc as sales_insert_timestamp_utc,
      row_number() over (
        partition by s.order_id, s.sku_id
        order by s.insert_timestamp_utc desc
      ) as rn
    from bronze.sales_bronze s
    join delta_keys k
      on k.order_id = s.order_id
     and k.sku_id = s.sku_id
  ) x
  where x.rn = 1
),
product_for_delta as (
  select *
  from (
    select
      p.sku_id,
      p.sku_description,
      p.price,
      p.insert_timestamp_utc as product_insert_timestamp_utc,
      row_number() over (
        partition by p.sku_id
        order by p.insert_timestamp_utc desc
      ) as rn
    from bronze.product_bronze p
    where p.sku_id is not null
  ) x
  where x.rn = 1
),
delta as (
  select
    s.order_id,
    s.sku_id,
    s.orderdate_utc,
    s.units,
    p.price,
    cast(cast(s.units as number(38,2)) * cast(p.price as number(38,2)) as number(38,2)) as revenue,
    p.sku_description,
    s.sales_insert_timestamp_utc,
    p.product_insert_timestamp_utc
  from sales_for_delta s
  left join product_for_delta p
    on p.sku_id = s.sku_id
)
merge into gold.revenue_obt as tgt
using delta as src
on tgt.order_id = src.order_id and tgt.sku_id = src.sku_id
when matched then update set
  orderdate_utc = src.orderdate_utc,
  units = src.units,
  price = src.price,
  revenue = src.revenue,
  sku_description = src.sku_description,
  sales_insert_timestamp_utc = src.sales_insert_timestamp_utc,
  product_insert_timestamp_utc = src.product_insert_timestamp_utc,
  load_dts_utc = current_timestamp,
  record_source = 'bronze.sales_bronze+bronze.product_bronze'
when not matched then insert (
  order_id, sku_id,
  orderdate_utc, units, price, revenue,
  sku_description,
  sales_insert_timestamp_utc, product_insert_timestamp_utc,
  load_dts_utc, record_source
)
values (
  src.order_id, src.sku_id,
  src.orderdate_utc, src.units, src.price, src.revenue,
  src.sku_description,
  src.sales_insert_timestamp_utc, src.product_insert_timestamp_utc,
  current_timestamp, 'bronze.sales_bronze+bronze.product_bronze'
);


