-- =============================================================================
-- 11_audit.sql: quem ENTROU e quem LEU cada tabela.
--
-- O Snowflake registra tudo sozinho. Não é preciso ligar nada, só consultar.
-- Os registros de snowflake.account_usage guardam 1 ano, mas chegam com
-- atraso de até algumas horas.
-- =============================================================================

use role accountadmin;
use warehouse nyc311_wh;

-- 1) Quem tentou entrar com o usuário de serviço, e de onde.
--    Esta função é dos últimos 7 dias e não tem o atraso do account_usage.
select
    event_timestamp,
    client_ip,
    first_authentication_factor,
    is_success,
    error_message
from table(nyc311.information_schema.login_history_by_user(
    user_name    => 'NYC311_DBT_PROD',
    result_limit => 50
))
order by event_timestamp desc;

-- 2) Quem leu cada tabela.
--    Uma consulta pode ler várias tabelas, e o Snowflake as guarda em uma
--    lista (JSON). O FLATTEN abre a lista: uma linha por tabela.
select
    lido.value:"objectName"::string as tabela,
    h.user_name                     as usuario,
    count(distinct h.query_id)      as consultas,
    max(h.query_start_time)         as ultima_leitura
from snowflake.account_usage.access_history as h,
    lateral flatten(input => h.base_objects_accessed) as lido
where lido.value:"objectDomain"::string = 'Table'
    and lido.value:"objectName"::string like 'NYC311%'
group by tabela, usuario
order by tabela, consultas desc;
