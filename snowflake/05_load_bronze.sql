-- =============================================================================
-- 05_load_bronze.sql: carrega o Parquet do NYC 311 na camada bronze.
--
-- Caminho do dado:
--   Parquet no Mac -> stage (área de recebimento) -> COPY INTO -> tabela
--
-- Roda como SYSADMIN porque as roles do dbt (nyc311_transformer_*) só leem o bronze.
-- =============================================================================

use role sysadmin;
use warehouse nyc311_wh;
use schema nyc311.bronze;

-- 1. File format: ensina o Snowflake a ler o arquivo.
create file format if not exists parquet_format
    type = parquet;

-- 2. Stage interno: guarda os arquivos antes da carga.
create stage if not exists nyc311_stage
    file_format = (format_name = 'parquet_format')
    comment = 'Recebe os Parquet do bronze';

-- 3. Envio do arquivo: feito fora deste script, pelo Snowsight, com o papel SYSADMIN:
--    Ingestion > Add Data > Load files into a Stage
--    Arquivo: data/bronze/nyc311/nyc311_2026-11.parquet

-- Confere o que chegou no stage.
list @nyc311_stage;

-- 4. Tabela: nomes e tipos das colunas são lidos do próprio Parquet.
--    ignore_case deixa os nomes em maiúsculas, o padrão do Snowflake.
create table if not exists service_requests
    using template (
        select array_agg(object_construct(*)) within group (order by order_id)
        from table(
            infer_schema(
                location => '@nyc311_stage',
                file_format => 'parquet_format',
                ignore_case => true
            )
        )
    );

-- 5. Carga: liga as colunas pelo nome.
--    Pode rodar de novo: o Snowflake pula os arquivos já carregados nesta tabela.
copy into service_requests
    from @nyc311_stage
    file_format = (format_name = 'parquet_format')
    match_by_column_name = case_insensitive;

-- 6. Conferência: novembro de 2026 tem 332.615 linhas.
select count(*) as total_linhas
from service_requests;
