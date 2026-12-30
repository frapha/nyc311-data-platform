-- =============================================================================
-- 13_cost_monitoring.sql: quanto se gastou, em qual máquina e por quem.
--
-- Os registros de snowflake.account_usage guardam 1 ano, mas chegam com
-- atraso: até 6 horas por warehouse e até 8 horas por usuário.
-- =============================================================================

use role accountadmin;
use warehouse nyc311_wh;

-- 1) Gasto por warehouse, nos últimos 30 dias.
--    ocioso = tempo ligado sem consulta. Se for alto, baixar o auto_suspend
--    ou juntar as cargas em menos horários.
select
    warehouse_name,
    round(sum(credits_used), 3)                        as creditos_total,
    round(sum(credits_used_compute), 3)                as creditos_maquina,
    round(sum(credits_attributed_compute_queries), 3)  as creditos_consultas,
    round(sum(credits_used_compute)
        - sum(credits_attributed_compute_queries), 3)  as creditos_ocioso
from snowflake.account_usage.warehouse_metering_history
where start_time >= dateadd('day', -30, current_timestamp())
group by warehouse_name
order by creditos_total desc;

-- 2) Gasto por usuário e warehouse, nos últimos 30 dias.
--    Não inclui tempo ocioso nem consultas de menos de 0,1 segundo.
select
    user_name,
    warehouse_name,
    count(*)                                   as consultas,
    round(sum(credits_attributed_compute), 4)  as creditos
from snowflake.account_usage.query_attribution_history
where start_time >= dateadd('day', -30, current_timestamp())
group by user_name, warehouse_name
order by creditos desc;

-- 3) Correção que saiu do relatório: o COMPUTE_WH, que vem pronto com a conta,
--    esperava 300 segundos parado antes de desligar. Duas consultas rápidas
--    o deixaram ligado por mais de 13 minutos.
alter warehouse compute_wh set auto_suspend = 60;

-- =============================================================================
-- Medição de 30/12/2026: pares de chamados do mesmo tipo e distrito, abertos
-- com até 1 hora de diferença (332.615 chamados, cache de resultado desligado).
--
--   versão           máquina   tempo   créditos (tempo / 3600 x preço por hora)
--   join             XSMALL    18 s    0,0050
--   join             MEDIUM    9,8 s   0,0109   mais rápida e 2,2x mais cara
--   função analítica XSMALL    1,1 s   0,0003   mesmo resultado, 16x mais barata
--
-- Conclusão: rever a consulta antes de aumentar a máquina.
-- =============================================================================

-- Antes: compara cada chamado com todos os do mesmo tipo e distrito.
--   select a.borough, count(*) as pares
--   from nyc311_dev.silver.silver_service_requests as a
--   join nyc311_dev.silver.silver_service_requests as b
--       on  a.borough = b.borough
--       and a.complaint_type = b.complaint_type
--       and a.unique_key < b.unique_key
--       and abs(datediff('second', a.created_at, b.created_at)) <= 3600
--   group by a.borough;

-- Depois: ordena por horário e olha só 1 hora para cada lado.
--   with vizinhos as (
--       select
--           borough,
--           count(*) over (
--               partition by borough, complaint_type
--               order by date_part('epoch_second', created_at)
--               range between 3600 preceding and 3600 following
--           ) - 1 as qtd
--       from nyc311_dev.silver.silver_service_requests
--   )
--   select borough, sum(qtd) / 2 as pares
--   from vizinhos
--   group by borough;
