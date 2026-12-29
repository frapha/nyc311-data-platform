-- =============================================================================
-- 01_warehouse.sql: a máquina que roda as consultas do projeto.
--
-- Um warehouse não guarda dados, só processa. Cobra por segundo ligado, com
-- mínimo de 60 segundos cada vez que liga.
-- Rodar no Snowsight (Workspaces), na ordem dos números dos arquivos.
-- =============================================================================

-- SYSADMIN cuida de bancos e warehouses. ACCOUNTADMIN só quando necessário.
use role sysadmin;

create or replace warehouse nyc311_wh
    -- Sempre declarar o tipo: sem ele, nossa conta criou um ADAPTIVE, em que o
    -- Snowflake decide o tamanho e não existe desligamento automático.
    warehouse_type = 'STANDARD'
    generation = '1'               -- geração do hardware: a 1 basta aqui
    warehouse_size = 'XSMALL'      -- o menor tamanho
    auto_suspend = 60              -- desliga após 60 segundos parado
    auto_resume = true             -- liga sozinho quando chega uma consulta
    initially_suspended = true     -- nasce desligado, sem gastar nada
    comment = 'NYC 311 data platform';

show warehouses;
