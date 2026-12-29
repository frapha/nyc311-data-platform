-- =============================================================================
-- 02_resource_monitor.sql: limite de gasto da conta.
--
-- Soma os créditos usados pelos warehouses, avisa e depois desliga tudo.
-- Não cobre recursos serverless nem de IA.
-- Os avisos por e-mail são ligados à parte: Settings > Notifications.
-- =============================================================================

-- Só o ACCOUNTADMIN pode criar este limite.
use role accountadmin;

create or replace resource monitor nyc311_monitor with
    credit_quota = 10                   -- limite total de créditos
    frequency = never                   -- não zera: vale para o teste inteiro
    start_timestamp = immediately       -- começa a contar agora
    triggers
        on 50 percent do notify              -- avisa
        on 75 percent do notify              -- avisa de novo
        on 90 percent do suspend             -- termina o que está rodando e desliga
        on 100 percent do suspend_immediate; -- desliga na hora

-- Sem esta linha, o vigia existe mas não vigia nada.
alter account set resource_monitor = nyc311_monitor;

show resource monitors;
