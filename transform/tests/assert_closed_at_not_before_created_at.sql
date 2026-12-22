-- =============================================================================
-- Teste SINGULAR: uma regra nossa, escrita como SELECT. (Os testes do
-- silver.yml são GENÉRICOS: já vêm prontos no dbt.)
--
-- A lógica é a mesma: a consulta procura as linhas que QUEBRAM a regra.
-- Regra: um chamado não pode fechar antes de abrir.
-- =============================================================================

-- severity = o que fazer quando achar linhas:
--   'error' = reprova (é o padrão)
--   'warn'  = só avisa. Usamos este porque o erro é da origem e já está
--             sinalizado na tabela; queremos acompanhar, não travar.
{{ config(severity='warn') }}

-- ref() aponta para um modelo que o dbt cria; source(), para o que ele só lê.
select unique_key, agency, created_at, closed_at
from {{ ref('silver_service_requests') }}
where has_invalid_closed_at
