-- =============================================================================
-- 03_database.sql: o banco e os schemas, um por camada.
--
-- Usa "if not exists", e não "or replace": recriar o banco apagaria os dados.
-- =============================================================================

use role sysadmin;

create database if not exists nyc311
    comment = 'NYC 311 data platform';

create schema if not exists nyc311.bronze comment = 'Dados como vieram da origem';
create schema if not exists nyc311.silver comment = 'Dados limpos e tipados';
create schema if not exists nyc311.gold   comment = 'Modelo estrela para análise';

show schemas in database nyc311;
