-- =============================================================================
-- generate_schema_name.sql: decide em qual SCHEMA cada modelo é criado.
--
-- O que é uma MACRO: uma função escrita em SQL + Jinja (o que fica entre {% %}
--          e {{ }}). Parecida com uma function do PL/SQL, mas ela devolve
--          TEXTO, que o dbt encaixa no comando antes de enviar ao banco.
--
-- Por que existe: o dbt já tem uma macro com este nome, que JUNTA o schema do
--          profiles.yml com o da pasta. O resultado seria "silver_gold".
--          Ao criar uma com o mesmo nome no projeto, a nossa vale no lugar.
--
-- Exemplo: models/gold/ tem "+schema: gold" no dbt_project.yml
--          -> as tabelas são criadas no schema gold.
-- =============================================================================

{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- if custom_schema_name is none -%}
        {#- A pasta não definiu schema: usa o padrão do profiles.yml. -#}
        {{ target.schema }}
    {%- else -%}
        {#- A pasta definiu: usa exatamente aquele nome. -#}
        {{ custom_schema_name | trim }}
    {%- endif -%}

{%- endmacro %}
