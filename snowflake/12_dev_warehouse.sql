-- =============================================================================
-- 12_dev_warehouse.sql: uma máquina só para DEV, com limite próprio.
--
-- Por que separar:
--   custo  = cada ambiente tem a sua conta e o seu teto
--   fôlego = uma consulta pesada em dev não atrasa a produção
--
-- O limite fica no warehouse, não na role: a role diz QUEM usa a máquina,
-- e o resource monitor diz QUANTO ela pode gastar.
-- =============================================================================

use role sysadmin;

create warehouse if not exists nyc311_dev_wh
    warehouse_type = 'STANDARD'
    generation = '1'
    warehouse_size = 'XSMALL'
    auto_suspend = 60
    auto_resume = true
    initially_suspended = true
    -- Cancela qualquer consulta com mais de 10 minutos. O padrão é 2 dias.
    statement_timeout_in_seconds = 600
    comment = 'Desenvolvimento, projeto nyc311';

-- Só o ACCOUNTADMIN cria e liga limites de gasto.
use role accountadmin;

create resource monitor if not exists nyc311_dev_monitor with
    credit_quota = 2                    -- teto de dev, por mês
    frequency = monthly
    start_timestamp = immediately
    triggers
        on 75 percent do notify
        on 100 percent do suspend;      -- termina o que está rodando e desliga

alter warehouse nyc311_dev_wh set resource_monitor = nyc311_dev_monitor;

-- A role de dev passa a usar só a máquina de dev.
use role securityadmin;
grant usage on warehouse nyc311_dev_wh to role nyc311_transformer_dev;
revoke usage on warehouse nyc311_wh from role nyc311_transformer_dev;

show warehouses like 'nyc311%';
