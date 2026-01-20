-- Load bronze.product_bronze from CSV in Snowflake
-- Requires:
-- - a stage: {{ stage }} containing the file `product_sample.csv`
-- - a CSV file format: {{ file_format }}
--
-- Notes:
-- - This is a simple demo load (append). Add file patterning / purge / on_error as needed.

copy into bronze.product_bronze (sku_id, sku_description, price, insert_timestamp_utc)
from (
  select
    $1::number(38,0)         as sku_id,
    $2::varchar              as sku_description,
    $3::number(18,2)         as price,
    $4::timestamp_ntz        as insert_timestamp_utc
  from {{ stage }}/product_sample.csv
)
file_format = (format_name = {{ file_format }})
on_error = 'continue';


