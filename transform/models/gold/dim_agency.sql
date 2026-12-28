-- =============================================================================
-- dim_agency.sql: DIMENSÃO dos órgãos que atendem os chamados.
--
-- Grão: uma linha por órgão.
-- Chave: agency, a sigla oficial (NYPD, HPD...). É uma chave natural: curta e
--        estável, então não criamos um código artificial (surrogate key).
-- =============================================================================

{{ config(materialized='table') }}

select
    agency,
    -- max_by(a, b) = o valor de "a" na linha com o maior "b". Aqui: o nome do
    -- chamado mais recente. Se o órgão mudar de nome, continua uma linha só.
    max_by(agency_name, created_at) as agency_name

from {{ ref('silver_service_requests') }}
group by agency
