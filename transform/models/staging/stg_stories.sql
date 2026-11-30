WITH source AS (
    SELECT *
    FROM {{ source('hn', 'stories_raw') }}
)

SELECT
    id,
    title,
    "by" AS author,
    '''use alias to avoid using SQL reserved word''' url,
    type,
    score,
    descendants,
    from_unixtime(time) AS published_at,
    "date" AS ingestion_date
FROM source
