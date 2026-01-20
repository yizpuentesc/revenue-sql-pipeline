-- Bronze: raw product ingest table
-- Dialect: Snowflake

create schema if not exists bronze;

create table if not exists bronze.product_bronze (
  sku_id                number(38, 0),
  sku_description       varchar,
  price                 number(18, 2),
  insert_timestamp_utc  timestamp_ntz
);


