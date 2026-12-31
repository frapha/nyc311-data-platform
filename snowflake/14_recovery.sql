-- =============================================================================
-- 14_recovery.sql: quanto passado guardar e como recuperar dados.
--
--   Time Travel = você mesmo recupera, com um comando, dentro do prazo
--   Fail-safe   = mais 7 dias, só pelo suporte do Snowflake
--
-- Decisão por camada: proteger mais o que não dá para refazer.
--
--   bronze        permanente, 7 dias  origem de tudo; recarregar é lento
--   silver, gold  transient, 1 dia    o dbt refaz a partir do bronze
--
-- Transient = tabela sem Fail-safe, com no máximo 1 dia de Time Travel.
-- É o padrão do dbt no Snowflake e sai mais barato no armazenamento.
-- =============================================================================

use role sysadmin;

-- No schema, o prazo vale para as tabelas atuais e para as futuras.
alter schema nyc311.bronze set data_retention_time_in_days = 7;

show tables in database nyc311;

-- =============================================================================
-- Roteiro de recuperação (testado em dev em 31/12/2026)
-- =============================================================================

-- Caso 1: a TABELA foi apagada (também existe para schema e banco).
--   show tables history like 'FCT_SERVICE_REQUESTS' in schema nyc311_dev.gold;
--   undrop table nyc311_dev.gold.fct_service_requests;

-- Caso 2: LINHAS foram apagadas ou alteradas por engano.
-- Pegar o número do comando errado: last_query_id() logo depois dele, ou o
-- Query History no Snowsight. Rodar o insert uma vez só.
--   set comando_errado = last_query_id();
--   insert into nyc311_dev.gold.fct_service_requests
--   select *
--   from nyc311_dev.gold.fct_service_requests before (statement => $comando_errado)
--   where borough = 'BROOKLYN';

-- Conferir: a contagem e o hash_agg de agora têm de ser iguais aos de antes.
--   select count(*), hash_agg(*) from nyc311_dev.gold.fct_service_requests;
--   select count(*), hash_agg(*)
--   from nyc311_dev.gold.fct_service_requests before (statement => $comando_errado);
