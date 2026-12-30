-- =============================================================================
-- 04_role.sql: as roles do dbt, uma por AMBIENTE, com o mínimo de permissões.
--
--   nyc311_transformer_prod = escreve só no banco nyc311      (oficial)
--   nyc311_transformer_dev  = escreve só no banco nyc311_dev  (testes)
--
-- Quem usa: pessoas recebem a de dev; a de prod é do usuário de serviço
-- (08_service_user.sql). As permissões da role de dev ficam no 07, porque
-- precisam ser refeitas a cada clone.
--
-- Trocar "frapha" pelo seu usuário do Snowflake.
--
-- Migração feita uma vez, quando havia uma role só para tudo:
--   alter role nyc311_transformer rename to nyc311_transformer_prod;
--   revoke role nyc311_transformer_prod from user frapha;
-- =============================================================================

use role securityadmin;

create role if not exists nyc311_transformer_prod
    comment = 'dbt em produção: lê bronze, escreve silver e gold do nyc311';
create role if not exists nyc311_transformer_dev
    comment = 'dbt em desenvolvimento: só enxerga o nyc311_dev';

-- O SYSADMIN herda as duas, para administrar o que elas criarem.
grant role nyc311_transformer_prod to role sysadmin;
grant role nyc311_transformer_dev  to role sysadmin;

-- A pessoa recebe só a de dev.
grant role nyc311_transformer_dev to user frapha;

-- As duas usam o mesmo warehouse.
grant usage on warehouse nyc311_wh to role nyc311_transformer_prod;
grant usage on warehouse nyc311_wh to role nyc311_transformer_dev;

-- Daqui para baixo, só prod: entrar no banco e nos schemas.
grant usage on database nyc311 to role nyc311_transformer_prod;
grant usage on all schemas in database nyc311 to role nyc311_transformer_prod;

-- Bronze: só leitura, inclusive das tabelas que ainda serão criadas
grant select on all tables in schema nyc311.bronze to role nyc311_transformer_prod;
grant select on future tables in schema nyc311.bronze to role nyc311_transformer_prod;

-- Silver e gold: pode criar
grant create table, create view on schema nyc311.silver to role nyc311_transformer_prod;
grant create table, create view on schema nyc311.gold to role nyc311_transformer_prod;

show grants to role nyc311_transformer_prod;
