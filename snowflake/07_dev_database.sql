-- =============================================================================
-- 07_dev_database.sql: cria (ou renova) o ambiente de DESENVOLVIMENTO.
--
--   nyc311      = prod, os dados oficiais
--   nyc311_dev  = dev, uma foto da prod para testar à vontade
--
-- CLONE não copia os dados: os dois bancos apontam para as mesmas
-- micropartições. Só o que mudar depois ocupa espaço novo.
--
-- ATENÇÃO: "or replace" apaga o dev atual. O que só existe lá se perde.
-- A direção importa: é sempre nyc311_dev CLONE nyc311, nunca o contrário.
-- =============================================================================

use role sysadmin;

create or replace database nyc311_dev clone nyc311;

-- O clone traz as tabelas ainda com a role de PROD como dona. Aqui o dev
-- passa inteiro para a role de DEV.
use role securityadmin;

-- Entrar no banco e nos schemas
grant usage on database nyc311_dev to role nyc311_transformer_dev;
grant usage on all schemas in database nyc311_dev to role nyc311_transformer_dev;

-- Bronze: só leitura
grant select on all tables in schema nyc311_dev.bronze to role nyc311_transformer_dev;
grant select on future tables in schema nyc311_dev.bronze to role nyc311_transformer_dev;

-- Silver e gold: pode criar
grant create table, create view on schema nyc311_dev.silver to role nyc311_transformer_dev;
grant create table, create view on schema nyc311_dev.gold to role nyc311_transformer_dev;

-- Troca a dona das tabelas clonadas. Sem isto, o dbt não consegue recriá-las.
-- "revoke current grants" tira as permissões antigas junto.
grant ownership on all tables in schema nyc311_dev.silver
    to role nyc311_transformer_dev revoke current grants;
grant ownership on all tables in schema nyc311_dev.gold
    to role nyc311_transformer_dev revoke current grants;

-- Teste do bloqueio (o último comando deve dar erro de permissão):
--   use role nyc311_transformer_dev;
--   use secondary roles none;
--   create table nyc311.gold.teste (id int);
