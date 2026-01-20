-- Silver (Data Vault): Hub - Product
-- Dialect: Snowflake

create schema if not exists silver;

create table if not exists silver.h_product (
  hk_product           varchar not null,
  sku_id               number(38, 0)  not null,
  load_dts_utc         timestamp_ntz not null,
  record_source        varchar not null,
  primary key (hk_product)
);


