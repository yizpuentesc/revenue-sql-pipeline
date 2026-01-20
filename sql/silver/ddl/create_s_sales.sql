-- Silver (Data Vault): Satellite - Sales measures
-- Dialect: Snowflake

create schema if not exists silver;

create table if not exists silver.s_sales (
  hk_sales_order        varchar not null,
  hashdiff              varchar not null,
  orderdate_utc         date,
  sales                 number(38, 0),
  effective_from_dts_utc timestamp_ntz not null,
  load_dts_utc          timestamp_ntz not null,
  record_source         varchar not null,
  primary key (hk_sales_order, hashdiff, load_dts_utc)
);


