-- Gold (OBT) full load: rebuild gold.revenue_obt from upstream sources
-- Source tables:
-- - bronze.sales_bronze (order + sku + units)
-- - bronze.product_bronze (sku attributes + price)

delete from gold.revenue_obt;

with sales_latest as (
  -- take latest record per (order_id, sku_id) by insert_timestamp_utc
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
    where s.order_id is not null
      and s.sku_id is not null
  ) x
  where x.rn = 1
),
product_latest as (
  -- take latest record per sku_id by insert_timestamp_utc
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
)
insert into gold.revenue_obt (
  order_id, sku_id,
  orderdate_utc, units, price, revenue,
  sku_description,
  sales_insert_timestamp_utc, product_insert_timestamp_utc,
  load_dts_utc, record_source
)
select
  s.order_id,
  s.sku_id,
  s.orderdate_utc,
  s.units,
  p.price,
  cast(cast(s.units as number(38,2)) * cast(p.price as number(38,2)) as number(38,2)) as revenue,
  p.sku_description,
  s.sales_insert_timestamp_utc,
  p.product_insert_timestamp_utc,
  current_timestamp as load_dts_utc,
  'bronze.sales_bronze+bronze.product_bronze' as record_source
from sales_latest s
left join product_latest p
  on p.sku_id = s.sku_id;


