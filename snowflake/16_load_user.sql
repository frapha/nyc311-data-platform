-- =============================================================================
-- 16_load_user.sql: role e usuário que SÓ carregam o bronze.
--
--   nyc311_loader_prod (role)  envia arquivos ao stage e insere no bronze
--   nyc311_load_prod (usuário) conta de serviço usada pelo script de carga
--
-- A carga não enxerga silver nem gold; o dbt não escreve no bronze.
-- Se uma das chaves vazar, o estrago fica em um lado só.
-- =============================================================================

-- 1) A role, herdada pelo SYSADMIN como as outras.
use role securityadmin;

create role if not exists nyc311_loader_prod
    comment = 'Carga em produção: só envia arquivos e insere no bronze';
grant role nyc311_loader_prod to role sysadmin;

-- 2) O mínimo para carregar. Sem delete, truncate nem drop.
grant usage on warehouse nyc311_wh to role nyc311_loader_prod;
grant usage on database nyc311 to role nyc311_loader_prod;
grant usage on schema nyc311.bronze to role nyc311_loader_prod;
grant usage on file format nyc311.bronze.parquet_format to role nyc311_loader_prod;
grant read, write on stage nyc311.bronze.nyc311_stage to role nyc311_loader_prod;
grant select, insert on table nyc311.bronze.service_requests to role nyc311_loader_prod;

show grants to role nyc311_loader_prod;

-- 3) O usuário de serviço. Antes, criar a chave dele no Terminal (uma vez):
--      openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out ~/.snowflake/nyc311_load_prod_key.p8 -nocrypt
--      openssl rsa -in ~/.snowflake/nyc311_load_prod_key.p8 -pubout -out ~/.snowflake/nyc311_load_prod_key.pub
--
--    Trocar <CHAVE_PUBLICA> pelo conteúdo do .pub, em uma linha só e sem as
--    linhas BEGIN/END. A chave privada NUNCA vai para o GitHub.
use role useradmin;

create user if not exists nyc311_load_prod
    type = service
    default_role = nyc311_loader_prod
    default_secondary_roles = ()
    default_warehouse = nyc311_wh
    comment = 'Carga do bronze em produção, projeto nyc311';

use role securityadmin;
grant role nyc311_loader_prod to user nyc311_load_prod;

use role accountadmin;
alter user nyc311_load_prod add key pair load_prod
    public_key = '<CHAVE_PUBLICA>'
    days_to_expiry = 90
    comment = 'carga em produção';

-- Mesma restrição de rede do dbt: os dois rodam no mesmo lugar.
alter user nyc311_load_prod set network_policy = nyc311_dbt_prod_policy;

show grants to user nyc311_load_prod;
