-- =============================================================================
-- 06_dbt_key_pair.sql: login do dbt por PAR DE CHAVES, sem senha.
--
-- Chave privada: fica só na máquina que roda o dbt. NUNCA vai para o GitHub.
-- Chave pública: cadastrada aqui, no usuário. Não é segredo.
--
-- 1) No Terminal, criar as duas (uma vez só):
--      mkdir -p -m 700 ~/.snowflake
--      openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out ~/.snowflake/nyc311_key.p8 -nocrypt
--      openssl rsa -in ~/.snowflake/nyc311_key.p8 -pubout -out ~/.snowflake/nyc311_key.pub
--
-- 2) Trocar abaixo "frapha" pelo seu usuário e <CHAVE_PUBLICA> pelo conteúdo
--    do .pub, em uma linha só e sem as linhas BEGIN/END.
-- =============================================================================

use role accountadmin;

alter user frapha add key pair dbt_nyc311
    public_key = '<CHAVE_PUBLICA>'
    days_to_expiry = 90
    comment = 'dbt local, projeto nyc311';

-- Conferir as chaves cadastradas:
--   show user key pairs for user frapha;
