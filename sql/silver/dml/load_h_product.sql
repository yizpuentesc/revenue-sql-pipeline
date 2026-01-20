-- Load Silver Hub: product
-- Incremental: insert new business keys
-- Source: bronze.product_bronze

insert into silver.h_product (hk_product, sku_id, load_dts_utc, record_source)
select
  md5_hex(to_varchar(p.sku_id)) as hk_product,
  p.sku_id,
  current_timestamp as load_dts_utc,
  'bronze.product_bronze' as record_source
from (
  select distinct sku_id
  from bronze.product_bronze
  where sku_id is not null
) p
left join silver.h_product h
  on h.hk_product = md5_hex(to_varchar(p.sku_id))
where h.hk_product is null;


