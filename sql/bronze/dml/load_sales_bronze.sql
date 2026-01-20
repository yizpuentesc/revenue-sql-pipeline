-- Load bronze.sales_bronze from CSV in Snowflake
-- Requires:
-- - a stage: {{ stage }} containing the file `sales_sample.csv`
-- - a CSV file format: {{ file_format }}

copy into bronze.sales_bronze (sku_id, order_id, sales, orderdate_utc, insert_timestamp_utc)
from (
  select
    $1::number(38,0)         as sku_id,
    $2::varchar              as order_id,
    $3::number(38,0)         as sales,
    $4::date                 as orderdate_utc,
    $5::timestamp_ntz        as insert_timestamp_utc
  from {{ stage }}/sales_sample.csv
)
file_format = (format_name = {{ file_format }})
on_error = 'continue';


