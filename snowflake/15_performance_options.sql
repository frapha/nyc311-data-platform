-- =============================================================================
-- 15_performance_options.sql: quando usar cada recurso de desempenho.
--
-- Tabelas comuns do Snowflake não têm índice. O que acelera a leitura é PULAR
-- micropartições que não têm o que se procura (pruning).
--
-- Ordem para decidir:
--   1. rever a consulta        (ver a medição em 13_cost_monitoring.sql)
--   2. ordenar na carga        order by, quase de graça
--   3. pagar por um recurso    só com tabela grande e uso frequente:
--
--      clustering           filtro por faixa (datas) em tabela enorme
--      search optimization  achar poucas linhas por um valor exato (um id)
--      materialized view    mesmo resumo pedido sempre, uma tabela, sem join
--
-- Cuidado: o dbt recria as tabelas a cada build. Search optimization e
-- materialized view ligados à mão nelas se perdem.
-- =============================================================================

use role sysadmin;
use warehouse nyc311_wh;

-- Mede o quanto a tabela está organizada por uma coluna. Só lê.
-- average_depth = partições a abrir para achar um valor. O ideal é 1.
select system$clustering_information(
    'nyc311.silver.silver_service_requests',
    '(created_at)'
);

-- Resultado em 31/12/2026: 7 partições, average_depth 7. É o pior caso, mas
-- ler as 7 leva menos de 1 segundo. Decisão: não pagar por clustering agora;
-- rever quando a tabela tiver centenas de partições.
