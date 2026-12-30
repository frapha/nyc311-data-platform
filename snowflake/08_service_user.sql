-- =============================================================================
-- 08_service_user.sql: o usuário de SERVIÇO, que roda o dbt em produção.
--
-- Usuário de serviço = conta de um sistema, não de uma pessoa. Não entra pelo
-- navegador nem tem senha: só chave. Se alguém sair da empresa, a carga continua.
--
-- 1) No Terminal, criar um par de chaves só dele (uma vez):
--      openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out ~/.snowflake/nyc311_dbt_prod_key.p8 -nocrypt
--      openssl rsa -in ~/.snowflake/nyc311_dbt_prod_key.p8 -pubout -out ~/.snowflake/nyc311_dbt_prod_key.pub
--
-- 2) Trocar <CHAVE_PUBLICA> pelo conteúdo do .pub, em uma linha só e sem as
--    linhas BEGIN/END. A chave privada NUNCA vai para o GitHub.
-- =============================================================================

use role useradmin;

create user if not exists nyc311_dbt_prod
    type = service                              -- proíbe senha e login no navegador
    default_role = nyc311_transformer_prod
    default_secondary_roles = ()                -- não soma nenhuma outra role
    default_warehouse = nyc311_wh
    comment = 'dbt em produção, projeto nyc311';

-- A única role que ele tem. É isso que limita o estrago se a chave vazar.
use role securityadmin;
grant role nyc311_transformer_prod to user nyc311_dbt_prod;

use role accountadmin;
alter user nyc311_dbt_prod add key pair dbt_prod
    public_key = '<CHAVE_PUBLICA>'
    days_to_expiry = 90
    comment = 'dbt em produção';

show grants to user nyc311_dbt_prod;
