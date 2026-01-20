-- Bronze: raw sales ingest table
-- Dialect: Snowflake

create schema if not exists bronze;

create table if not exists bronze.sales_bronze (
  sku_id                number(38, 0),
  order_id              varchar,
  sales                 number(38, 0),
  orderdate_utc         date,
  insert_timestamp_utc  timestamp_ntz
);


