-- OBT-friendly view for BI tools (PowerBI)

create schema if not exists gold;

create or replace view gold.v_revenue_obt_powerbi as
select
  order_id,
  sku_id,
  sku_description,
  orderdate_utc,
  units,
  price,
  revenue
from gold.revenue_obt;


