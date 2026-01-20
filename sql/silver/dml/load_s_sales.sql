-- Load Silver Satellite: sales measures
-- Incremental: insert when hashdiff changes for a given hk_sales_order
-- Source: bronze.sales_bronze

with latest_sales as (
  -- In the sample data there can be multiple rows per order_id; take the latest record by insert_timestamp_utc
  select *
  from (
    select
      s.*,
      row_number() over (partition by s.order_id order by s.insert_timestamp_utc desc) as rn
    from bronze.sales_bronze s
    where s.order_id is not null
  ) x
  where x.rn = 1
),
staged as (
  select
    md5_hex(to_varchar(order_id)) as hk_sales_order,
    md5_hex(
      coalesce(to_varchar(orderdate_utc), '') || '|' ||
      coalesce(to_varchar(sales), '')
    ) as hashdiff,
    orderdate_utc,
    cast(sales as number(38,0)) as sales,
    cast(insert_timestamp_utc as timestamp_ntz) as effective_from_dts_utc,
    current_timestamp as load_dts_utc,
    'bronze.sales_bronze' as record_source
  from latest_sales
)
insert into silver.s_sales (
  hk_sales_order, hashdiff, orderdate_utc, sales,
  effective_from_dts_utc, load_dts_utc, record_source
)
select
  s.hk_sales_order, s.hashdiff, s.orderdate_utc, s.sales,
  coalesce(s.effective_from_dts_utc, current_timestamp) as effective_from_dts_utc,
  s.load_dts_utc,
  s.record_source
from staged s
left join (
  select hk_sales_order, max(load_dts_utc) as max_load_dts_utc
  from silver.s_sales
  group by hk_sales_order
) last_load
  on last_load.hk_sales_order = s.hk_sales_order
left join silver.s_sales last_sat
  on last_sat.hk_sales_order = s.hk_sales_order
 and last_sat.load_dts_utc = last_load.max_load_dts_utc
where last_sat.hk_sales_order is null
   or last_sat.hashdiff <> s.hashdiff;


