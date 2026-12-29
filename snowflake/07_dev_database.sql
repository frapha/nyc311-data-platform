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

-- O clone traz as permissões dos schemas e das tabelas, inclusive a posse
-- (ownership). A do BANCO não vem: sem ela, o dbt não entra.
grant usage on database nyc311_dev to role nyc311_transformer;

-- Garante a leitura de tabelas que ainda serão criadas no bronze do dev.
use role securityadmin;
grant select on future tables in schema nyc311_dev.bronze to role nyc311_transformer;
