-- Load Silver Link: product <-> sales order
-- Grain: (sku_id, order_id)
-- Source: bronze.sales_bronze

with src as (
  select distinct
    md5_hex(to_varchar(s.sku_id)) as hk_product,
    md5_hex(to_varchar(s.order_id)) as hk_sales_order,
    md5_hex(
      md5_hex(to_varchar(s.sku_id)) || '|' || md5_hex(to_varchar(s.order_id))
    ) as hk_product_sales
  from bronze.sales_bronze s
  where s.sku_id is not null
    and s.order_id is not null
)
insert into silver.l_product_sales (hk_product_sales, hk_product, hk_sales_order, load_dts_utc, record_source)
select
  src.hk_product_sales,
  src.hk_product,
  src.hk_sales_order,
  current_timestamp as load_dts_utc,
  'bronze.sales_bronze' as record_source
from src
left join silver.l_product_sales l
  on l.hk_product_sales = src.hk_product_sales
where l.hk_product_sales is null;


