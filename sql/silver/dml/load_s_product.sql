-- Load Silver Satellite: product attributes
-- Incremental: insert when hashdiff changes for a given hk_product
-- Source: bronze.product_bronze

with staged as (
  select
    md5_hex(to_varchar(p.sku_id)) as hk_product,
    md5_hex(
      coalesce(to_varchar(p.sku_description), '') || '|' ||
      coalesce(to_varchar(p.price), '')
    ) as hashdiff,
    p.sku_description,
    cast(p.price as number(18, 2)) as price,
    cast(p.insert_timestamp_utc as timestamp_ntz) as effective_from_dts_utc,
    current_timestamp as load_dts_utc,
    'bronze.product_bronze' as record_source
  from bronze.product_bronze p
  where p.sku_id is not null
)
insert into silver.s_product (
  hk_product, hashdiff, sku_description, price,
  effective_from_dts_utc, load_dts_utc, record_source
)
select
  s.hk_product, s.hashdiff, s.sku_description, s.price,
  coalesce(s.effective_from_dts_utc, current_timestamp) as effective_from_dts_utc,
  s.load_dts_utc,
  s.record_source
from staged s
left join (
  select hk_product, max(load_dts_utc) as max_load_dts_utc
  from silver.s_product
  group by hk_product
) last_load
  on last_load.hk_product = s.hk_product
left join silver.s_product last_sat
  on last_sat.hk_product = s.hk_product
 and last_sat.load_dts_utc = last_load.max_load_dts_utc
where last_sat.hk_product is null
   or last_sat.hashdiff <> s.hashdiff;


