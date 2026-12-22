-- =============================================================================
-- silver_service_requests.sql: o primeiro MODELO do projeto.
--
-- O que é: um SELECT salvo em arquivo. O dbt cria a tabela com ele; ninguém
--          escreve CREATE TABLE. O nome do arquivo vira o nome da tabela.
-- O que faz: lê o bronze (tudo texto) e entrega os dados limpos e tipados.
-- Grão: uma linha por chamado (unique_key), igual ao bronze.
-- =============================================================================

-- materialized = COMO o dbt grava o resultado:
--   'view'  = guarda só o SELECT, que roda de novo a cada consulta
--   'table' = guarda os dados prontos; é recriada a cada "dbt run"
{{ config(materialized='table') }}

select
    -- Identificação
    unique_key,

    -- Datas: de texto para TIMESTAMP, para poder calcular e filtrar por período.
    -- closed_at fica nulo quando o chamado ainda não foi fechado.
    cast(created_date as timestamp)                   as created_at,
    cast(closed_date as timestamp)                    as closed_at,
    cast(resolution_action_updated_date as timestamp) as resolution_updated_at,

    -- Sinaliza fechamento ANTERIOR à abertura (erro que já vem da origem).
    -- A linha fica, porque o chamado é real; quem calcula duração filtra por
    -- esta coluna. O coalesce troca nulo por false: chamado sem data de
    -- fechamento não é erro.
    coalesce(
        cast(closed_date as timestamp) < cast(created_date as timestamp),
        false
    ) as has_invalid_closed_at,

    -- Quem atende
    agency,
    agency_name,

    -- O problema. trim tira espaços das pontas e upper põe em maiúsculas:
    -- "Heat/Hot Water" e "HEAT/HOT WATER" viram um grupo só.
    upper(trim(complaint_type)) as complaint_type,
    descriptor,
    status,
    resolution_description,

    -- Como o chamado foi aberto (telefone, site, aplicativo...)
    open_data_channel_type as channel,

    -- Onde. O CEP continua texto: é um código, não um número para somar.
    borough,
    incident_zip,
    incident_address,
    location_type,
    cast(latitude as double)  as latitude,
    cast(longitude as double) as longitude

from {{ source('bronze', 'service_requests') }}
