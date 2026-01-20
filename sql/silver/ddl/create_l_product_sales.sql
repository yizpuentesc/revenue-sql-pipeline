-- Silver (Data Vault): Link - Product <-> Sales Order
-- Dialect: Snowflake

create schema if not exists silver;

create table if not exists silver.l_product_sales (
  hk_product_sales     varchar not null,
  hk_product           varchar not null,
  hk_sales_order       varchar not null,
  load_dts_utc         timestamp_ntz not null,
  record_source        varchar not null,
  primary key (hk_product_sales)
);


