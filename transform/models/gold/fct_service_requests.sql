-- =============================================================================
-- fct_service_requests.sql: tabela FATO dos chamados.
--
-- Grão: uma linha por chamado (unique_key).
-- Liga-se às dimensões por: agency (dim_agency) e borough (dim_borough).
-- Medida: resolution_hours.
-- =============================================================================

{{ config(materialized='table') }}

select
    unique_key,

    -- Chaves das dimensões
    agency,
    borough,

    -- Atributos do próprio chamado
    complaint_type,
    channel,
    status,

    -- Datas
    created_at,
    closed_at,

    -- Horas entre abertura e fechamento. Fica nulo em dois casos: chamado ainda
    -- sem fechamento e chamado com data inválida (os sinalizados no silver).
    -- O nulo fica de fora de médias e medianas, sem distorcer o resultado.
    --
    -- dbt.datediff é uma função do dbt que escreve o SQL certo para cada banco:
    -- o mesmo código vai funcionar no DuckDB e no Snowflake.
    case
        when not has_invalid_closed_at
        then {{ dbt.datediff('created_at', 'closed_at', 'minute') }} / 60.0
    end as resolution_hours,

    has_invalid_closed_at

from {{ ref('silver_service_requests') }}
