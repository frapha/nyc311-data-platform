-- =============================================================================
-- 04_role.sql: a role que o dbt usa, só com as permissões necessárias.
--
-- Bronze: só leitura. Silver e gold: cria tabelas e views.
-- Trocar "frapha" pelo seu usuário do Snowflake.
-- =============================================================================

use role securityadmin;

create role if not exists nyc311_transformer
    comment = 'Usada pelo dbt: lê bronze, escreve silver e gold';

-- Quem recebe a role
grant role nyc311_transformer to role sysadmin;
grant role nyc311_transformer to user frapha;

-- Usar o warehouse, entrar no banco e nos schemas
grant usage on warehouse nyc311_wh to role nyc311_transformer;
grant usage on database nyc311 to role nyc311_transformer;
grant usage on all schemas in database nyc311 to role nyc311_transformer;

-- Bronze: só leitura, inclusive das tabelas que ainda serão criadas
grant select on all tables in schema nyc311.bronze to role nyc311_transformer;
grant select on future tables in schema nyc311.bronze to role nyc311_transformer;

-- Silver e gold: pode criar
grant create table, create view on schema nyc311.silver to role nyc311_transformer;
grant create table, create view on schema nyc311.gold to role nyc311_transformer;

show grants to role nyc311_transformer;

-- Teste do bloqueio (o último comando deve dar "Insufficient privileges"):
--   use role nyc311_transformer;
--   use secondary roles none;
--   create table nyc311.bronze.teste (id int);
