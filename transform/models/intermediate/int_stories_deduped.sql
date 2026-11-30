with ranked as (
    select
        *,
        row_number() over (
            partition by id
            order by ingestion_date desc, score desc
        ) as rn
    from {{ ref('stg_stories') }}
)

select
    id, title, author, url, type, score, descendants, published_at, ingestion_date
from ranked
where rn = 1