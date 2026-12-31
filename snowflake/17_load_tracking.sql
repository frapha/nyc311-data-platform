-- =============================================================================
-- 17_load_tracking.sql: de qual ARQUIVO veio cada linha e QUANDO foi carregada.
--
-- Com isso dá para achar as linhas de um arquivo com problema e saber até que
-- hora os dados estão atualizados.
--
-- O "_" no início separa as colunas de controle das que vêm da prefeitura.
-- Quem preenche é o COPY INTO, com o include_metadata.
-- =============================================================================

use role sysadmin;
use warehouse nyc311_wh;

alter table nyc311.bronze.service_requests
    add column if not exists _source_file varchar
        comment 'Caminho do arquivo no stage';

alter table nyc311.bronze.service_requests
    add column if not exists _loaded_at timestamp_ltz
        comment 'Hora em que a carga leu o arquivo';

-- Quantas linhas têm a origem registrada.
select
    count(*)             as linhas,
    count(_source_file)  as com_arquivo,
    count(_loaded_at)    as com_hora
from nyc311.bronze.service_requests;

-- =============================================================================
-- Migração feita uma vez, em 31/12/2026: esvaziar a tabela e carregar de novo
-- com load_snowflake.py, para todas as linhas terem origem registrada.
-- Sem esvaziar antes, os chamados entrariam em dobro.
--
--   truncate table nyc311.bronze.service_requests;
--   remove @nyc311.bronze.nyc311_stage/nyc311_2026-11.parquet;
--
-- Para voltar atrás, dentro dos 7 dias de Time Travel (ver 14_recovery.sql):
--   insert into nyc311.bronze.service_requests
--   select * from nyc311.bronze.service_requests
--       before (statement => '<query id do truncate>');
-- =============================================================================
