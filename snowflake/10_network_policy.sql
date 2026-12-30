-- =============================================================================
-- 10_network_policy.sql: de ONDE o usuário de serviço pode entrar.
--
-- Com a chave ele prova quem é; com a network policy, só entra dos endereços
-- autorizados. Uma chave copiada não funciona em outra rede.
--
-- São duas peças:
--   network rule   = a lista de endereços
--   network policy = o que aplica a lista a um usuário
--
-- Vale só para o usuário de serviço. Aplicar na CONTA inteira com a lista
-- errada tranca todo mundo para fora, inclusive o administrador.
--
-- Trocar <SEU_IP> pelo endereço que o Snowflake enxerga:
--   select current_ip_address();
-- Não publicar o endereço real. O IP de internet residencial costuma mudar;
-- em uma empresa, usa-se o IP fixo do servidor que roda o dbt.
-- =============================================================================

-- Banco separado para as regras de segurança: não entra no clone de dev nem
-- fica ao alcance das roles do dbt.
use role sysadmin;
create database if not exists nyc311_security
    comment = 'Regras de segurança do projeto nyc311';
create schema if not exists nyc311_security.policies
    comment = 'Regras de rede e de proteção de dados';

use role accountadmin;

create network rule if not exists nyc311_security.policies.dbt_prod_ips
    type = ipv4
    mode = ingress                      -- ingress = quem ENTRA no Snowflake
    value_list = ('<SEU_IP>')
    comment = 'Endereços de onde o dbt de produção roda';

create network policy if not exists nyc311_dbt_prod_policy
    allowed_network_rule_list = ('nyc311_security.policies.dbt_prod_ips')
    comment = 'Restringe o usuário de serviço do dbt';

alter user nyc311_dbt_prod set network_policy = nyc311_dbt_prod_policy;

-- Se o IP mudar, basta atualizar a lista:
--   alter network rule nyc311_security.policies.dbt_prod_ips
--       set value_list = ('<NOVO_IP>');
