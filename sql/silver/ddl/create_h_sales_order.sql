-- Silver (Data Vault): Hub - Sales Order
-- Dialect: Snowflake

create schema if not exists silver;

create table if not exists silver.h_sales_order (
  hk_sales_order       varchar not null,
  order_id             varchar not null,
  load_dts_utc         timestamp_ntz not null,
  record_source        varchar not null,
  primary key (hk_sales_order)
);


