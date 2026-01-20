-- Load Silver Hub: sales order
-- Incremental: insert new business keys
-- Source: bronze.sales_bronze

insert into silver.h_sales_order (hk_sales_order, order_id, load_dts_utc, record_source)
select
  md5_hex(to_varchar(s.order_id)) as hk_sales_order,
  s.order_id,
  current_timestamp as load_dts_utc,
  'bronze.sales_bronze' as record_source
from (
  select distinct order_id
  from bronze.sales_bronze
  where order_id is not null
) s
left join silver.h_sales_order h
  on h.hk_sales_order = md5_hex(to_varchar(s.order_id))
where h.hk_sales_order is null;


