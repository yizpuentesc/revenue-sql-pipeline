-- Silver (Data Vault): Satellite - Product attributes
-- Dialect: Snowflake

create schema if not exists silver;

create table if not exists silver.s_product (
  hk_product           varchar not null,
  hashdiff             varchar not null,
  sku_description      varchar,
  price                number(18, 2),
  effective_from_dts_utc timestamp_ntz not null,
  load_dts_utc         timestamp_ntz not null,
  record_source        varchar not null,
  primary key (hk_product, hashdiff, load_dts_utc)
);


