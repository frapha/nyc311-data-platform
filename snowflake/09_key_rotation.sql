-- =============================================================================
-- 09_key_rotation.sql: troca a chave do usuário de serviço SEM parar a carga.
--
-- Fazer antes de a chave vencer (90 dias) ou na hora, se houver suspeita de
-- vazamento. Por um tempo as duas chaves funcionam: é o que evita a parada.
--
-- 1) No Terminal, gerar o par novo (sem apagar o atual):
--      openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out ~/.snowflake/nyc311_dbt_prod_key_new.p8 -nocrypt
--      openssl rsa -in ~/.snowflake/nyc311_dbt_prod_key_new.p8 -pubout -out ~/.snowflake/nyc311_dbt_prod_key_new.pub
-- 2) Rodar o ROTATE abaixo com a chave pública nova, em uma linha só.
-- 3) Trocar o arquivo da chave que o dbt usa e testar com dbt debug.
-- 4) Desligar a chave velha.
-- =============================================================================

use role accountadmin;

-- A chave nova assume o nome DBT_PROD. A velha vira DBT_PROD_ROTATED_<numero>
-- e continua valendo pelo prazo abaixo.
alter user nyc311_dbt_prod rotate key pair dbt_prod
    public_key = '<CHAVE_PUBLICA_NOVA>'
    expire_rotated_key_pair_after_hours = 24;

show user key pairs for user nyc311_dbt_prod;

-- Só depois de o dbt funcionar com a chave nova. Trocar <numero> pelo que
-- aparece na lista acima.
--   alter user nyc311_dbt_prod remove key pair dbt_prod_rotated_<numero>;
