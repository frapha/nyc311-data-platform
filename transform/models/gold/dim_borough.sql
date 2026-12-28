-- =============================================================================
-- dim_borough.sql: DIMENSÃO dos distritos (boroughs) de Nova York.
--
-- Grão: uma linha por distrito, mais a linha "Unspecified" (não informado).
--       Essa linha existe para que todo chamado encontre seu par no join.
-- Chave: borough, como vem da origem.
-- =============================================================================

{{ config(materialized='table') }}

with boroughs as (
    select distinct borough
    from {{ ref('silver_service_requests') }}
)

select
    borough,

    -- O condado (county) é outro nome oficial da mesma área e não vem na
    -- origem. Serve para cruzar com bases públicas que usam condado.
    case borough
        when 'MANHATTAN'     then 'New York'
        when 'BROOKLYN'      then 'Kings'
        when 'QUEENS'        then 'Queens'
        when 'BRONX'         then 'Bronx'
        when 'STATEN ISLAND' then 'Richmond'
    end as county

from boroughs
