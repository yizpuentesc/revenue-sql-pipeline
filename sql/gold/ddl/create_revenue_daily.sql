-- Gold (OBT): one big table for analytics (order + sku grain)
-- This is intentionally denormalized for BI friendliness.
-- Dialect: Snowflake

create schema if not exists gold;

create table if not exists gold.revenue_obt (
  -- keys
  order_id                varchar not null,
  sku_id                  number(38, 0)  not null,

  -- dates / metrics
  orderdate_utc           date,
  units                   number(38, 0),
  price                   number(18, 2),
  revenue                 number(38, 2),

  -- descriptive attributes
  sku_description         varchar,

  -- lineage / auditing
  sales_insert_timestamp_utc    timestamp_ntz,
  product_insert_timestamp_utc  timestamp_ntz,
  load_dts_utc                  timestamp_ntz not null,
  record_source                 varchar not null,

  primary key (order_id, sku_id)
);


