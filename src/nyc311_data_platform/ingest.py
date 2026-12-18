# =============================================================================
# ingest.py — baixa chamados do NYC 311 da API pública da prefeitura de NY.
#
# Como rodar (sempre a partir da pasta do projeto):
#     uv run python -m nyc311_data_platform.ingest --month 2026-11
#
# Estamos construindo este arquivo em blocos:
#   BLOCO 1: provar que conseguimos conversar com a API e trazer 5 linhas.
#   BLOCO 2: filtrar só os chamados de um mês (ex.: novembro/2026).
#   BLOCO 3: escolher o mês no comando (--month) e buscar TODAS as linhas,
#            página por página.
#   BLOCO 4: salvar cada página, sem alterar nada, num arquivo JSON em
#            data/raw/  (a camada "raw": o dado exatamente como veio).
#   BLOCO 5: juntar as páginas num único arquivo Parquet em data/bronze/,
#            usando o DuckDB.
# =============================================================================


# -----------------------------------------------------------------------------
# IMPORTS
# "import" traz para o nosso arquivo código que outra pessoa já escreveu.
# É como adicionar uma referência a uma biblioteca antes de usá-la.
# -----------------------------------------------------------------------------

# argparse: lê os parâmetros digitados no comando (ex.: --month 2026-11).
# Vem com o Python (biblioteca padrão), nada a instalar.
import argparse

# json: converte objetos Python de volta para texto JSON, para salvar em arquivo.
import json

# shutil: operações com pastas e arquivos ("shell utilities").
# Vamos usar para APAGAR uma pasta inteira (como um "rm -r").
import shutil

# date: tipo de DATA que já vem com o Python (biblioteca padrão, nada a instalar).
# "from datetime import date" = do módulo datetime, traga só o "date".
from datetime import date

# Path: representa um CAMINHO de pasta/arquivo e sabe criar, testar e gravar.
# Com ele, "pasta / 'arquivo.json'" monta o caminho com a barra certa.
from pathlib import Path

# duckdb: o banco analítico que roda dentro do Python (o mesmo da CLI que
# você instalou com brew, só que como biblioteca). Instalado com "uv add".
import duckdb

# requests: a biblioteca que faz chamadas web (o "curl" do Python).
# Instalamos com "uv add requests".
import requests


# -----------------------------------------------------------------------------
# CONSTANTES
# Valores fixos que o script usa. Por convenção, em Python, nomes TODOS EM
# MAIÚSCULAS indicam "isto não muda durante a execução".
# Ficam no topo para você achar e alterar num lugar só.
# -----------------------------------------------------------------------------

# Endereço da base 311 (id "erm2-nwe9") — o mesmo que você usou no curl.
API_URL = "https://data.cityofnewyork.us/resource/erm2-nwe9.json"

# Quantas linhas pedir por página. 50 mil é o máximo recomendado pela API
# para uma página só. O "_" é só para facilitar a leitura: 50_000 = 50000.
PAGE_SIZE = 50_000

# (A constante MONTH saiu daqui: agora o mês vem do comando, via --month.)

# Pasta da camada RAW. É um caminho RELATIVO: parte da pasta onde você roda
# o comando (a raiz do projeto). O .gitignore já impede que "data/" vá
# para o GitHub.
RAW_DIR = Path("data/raw/nyc311")

# Pasta da camada BRONZE: o mesmo dado do raw, num formato prático (Parquet).
BRONZE_DIR = Path("data/bronze/nyc311")


# -----------------------------------------------------------------------------
# FUNÇÃO month_range
# Recebe um mês ("2026-11") e devolve DOIS textos: o início desse mês e o
# início do mês seguinte. Vamos usar no filtro assim:
#     created_date >= início   AND   created_date < início_do_próximo
#
# Por que "< início do próximo" e não "<= 30/11"? Porque created_date tem hora.
# "<= '2026-11-30'" perderia tudo de 30/11 depois de 00:00:00.
# É o mesmo cuidado que você toma num WHERE com datas no Oracle.
#
# "month: str" diz que o parâmetro é texto (str = string).
# "-> tuple[str, str]" diz que a função devolve um PAR de textos.
# -----------------------------------------------------------------------------
def month_range(month: str) -> tuple[str, str]:
    # "2026-11".split("-") separa o texto no hífen: ["2026", "11"].
    # map(int, ...) converte cada pedaço para número inteiro: 2026 e 11.
    # E "year, mon = ..." guarda o primeiro em year e o segundo em mon.
    year, mon = map(int, month.split("-"))

    # Primeiro dia do mês pedido: date(2026, 11, 1).
    start = date(year, mon, 1)

    # Primeiro dia do mês seguinte. Dezembro é caso especial: vira janeiro
    # do ANO seguinte. Isto é um "if" em uma linha só (como um CASE WHEN):
    #     valor_se_verdadeiro  if  condição  else  valor_se_falso
    end = date(year + 1, 1, 1) if mon == 12 else date(year, mon + 1, 1)

    # Devolve no formato que a API entende: "2026-11-01T00:00:00".
    # (Uma data dentro de f-string vira texto "AAAA-MM-DD" automaticamente.)
    return f"{start}T00:00:00", f"{end}T00:00:00"


# -----------------------------------------------------------------------------
# FUNÇÃO fetch_page  (NOVA no bloco 3)
# Busca UMA página: no máximo PAGE_SIZE linhas, a partir da posição "offset".
#
# Paginação é como ler um livro grande: página 0 = linhas 0 a 49.999,
# página 1 = linhas 50.000 a 99.999, e assim por diante.
# Em SQL seria:   ... ORDER BY unique_key LIMIT 50000 OFFSET 50000
#
# "-> list[dict]" diz que a função devolve uma LISTA de DICIONÁRIOS
# (uma lista de chamados, cada chamado com seus campos).
# -----------------------------------------------------------------------------
def fetch_page(start: str, end: str, offset: int) -> list[dict]:
    params = {
        # $where = o WHERE da consulta. As aspas simples em volta das datas
        # são exigidas pela API, igual a uma data literal em SQL.
        "$where": f"created_date >= '{start}' AND created_date < '{end}'",
        # MUITO IMPORTANTE para paginar: uma ordem ESTÁVEL e ÚNICA.
        # Sem ORDER BY, o banco pode devolver as linhas em ordem diferente a
        # cada chamada, e aí uma linha poderia aparecer em duas páginas (ou
        # em nenhuma). unique_key é a chave primária: nunca se repete.
        "$order": "unique_key",
        "$limit": PAGE_SIZE,  # tamanho da página
        "$offset": offset,  # quantas linhas pular antes de começar
    }

    # Faz a chamada HTTP GET (o mesmo tipo de pedido que um navegador faz).
    # timeout=120: se a API não responder em 2 minutos, desiste com erro,
    # em vez de ficar travado para sempre. (Páginas grandes demoram mais.)
    response = requests.get(API_URL, params=params, timeout=120)

    # Se a API devolveu erro (ex.: 404 não encontrado, 500 erro no servidor),
    # esta linha interrompe o script e mostra o erro. Sem ela, o script
    # seguiria em frente com uma resposta inválida, sem você perceber.
    response.raise_for_status()

    # .json() converte o texto JSON da resposta em objetos Python:
    # a lista [ ] vira uma "list" e cada registro { } vira um "dict".
    # "return" devolve esse resultado para quem chamou a função.
    return response.json()


# -----------------------------------------------------------------------------
# FUNÇÃO to_parquet  (NOVA no bloco 5)
# Lê TODAS as páginas JSON do mês e grava UM arquivo Parquet.
#
# Parquet é um formato COLUNAR e comprimido: guarda os valores de cada coluna
# juntos (todos os "borough", depois todos os "status"...). Como valores de
# uma mesma coluna se repetem muito, comprimem muito bem. E uma consulta que
# usa só 3 colunas lê só essas 3 do disco. É o padrão de data lakes;
# Snowflake, Databricks, Spark e DuckDB leem Parquet nativamente.
#
# Quem faz o trabalho pesado é o DuckDB, com SQL. O Python só monta o comando.
# -----------------------------------------------------------------------------
def to_parquet(month: str, month_dir: Path) -> Path:
    # Garante que a pasta bronze existe. exist_ok=True: se já existir,
    # tudo bem, não dá erro.
    BRONZE_DIR.mkdir(parents=True, exist_ok=True)

    # Arquivo de destino: data/bronze/nyc311/nyc311_2026-11.parquet
    target = BRONZE_DIR / f"nyc311_{month}.parquet"

    # O SQL entre três aspas (""") pode ocupar várias linhas.
    #
    # read_json('.../*.json', ...) lê TODOS os arquivos .json da pasta como
    # se fossem UMA tabela (o * é um curinga: "qualquer nome").
    #   union_by_name = true → páginas podem ter colunas diferentes (a API
    #       omite campos vazios); o DuckDB junta pelo NOME da coluna e
    #       preenche o que faltar com NULL.
    #   sample_size = -1 → olhar TODAS as linhas para descobrir as colunas e
    #       os tipos, não só uma amostra. Sem isso, uma coluna rara (que só
    #       aparece em poucas linhas) poderia ser ignorada.
    #
    # COPY (consulta) TO 'arquivo' (FORMAT parquet) grava o resultado da
    # consulta num arquivo Parquet. Parecido com um "CREATE TABLE AS SELECT",
    # só que o destino é um arquivo em vez de uma tabela.
    duckdb.sql(f"""
        COPY (
            SELECT *
            FROM read_json('{month_dir}/*.json',
                           union_by_name = true,
                           sample_size = -1)
        ) TO '{target}' (FORMAT parquet)
    """)

    # Conferência: contar as linhas do Parquet que acabamos de gravar.
    # O DuckDB consulta um arquivo Parquet direto, como se fosse uma tabela.
    # .fetchall() traz o resultado como lista de linhas: [(332613,)].
    # [0][0] = 1ª linha, 1ª coluna → 332613.
    rows = duckdb.sql(f"SELECT count(*) FROM '{target}'").fetchall()[0][0]
    print(f"Parquet: {rows:,} linhas gravadas em {target}")

    return target


# -----------------------------------------------------------------------------
# FUNÇÃO main
# "def" cria uma FUNÇÃO: um bloco de código com nome, que roda quando chamado.
# Por convenção, "main" é a função principal, o ponto de partida do script.
#
# Em Python, o que define o que está DENTRO da função é o recuo (4 espaços).
# Não existe BEGIN/END nem chaves { } como no PL/SQL ou Java.
#
# "-> None" é só uma anotação dizendo "esta função não devolve nada".
# -----------------------------------------------------------------------------
def main() -> None:
    # --- 1. Ler o mês digitado no comando --------------------------------
    # O ArgumentParser é o "leitor de parâmetros". Declaramos que existe um
    # parâmetro --month, obrigatório. Bônus: ele cria um --help sozinho.
    #   uv run python -m nyc311_data_platform.ingest --help
    parser = argparse.ArgumentParser(description="Baixa um mês do NYC 311.")
    parser.add_argument("--month", required=True, help="Mês no formato AAAA-MM")
    args = parser.parse_args()  # lê o que foi digitado
    # A partir daqui, args.month tem o texto digitado, ex.: "2026-11".

    start, end = month_range(args.month)
    print(f"Período: de {start} até antes de {end}")

    # --- 2. Preparar a pasta do mês (NOVO no bloco 4) ---------------------
    # Uma pasta por mês: data/raw/nyc311/month=2026-11/
    # O formato "coluna=valor" no nome da pasta é um padrão de data lakes
    # chamado "particionamento Hive". DuckDB, Spark, Snowflake e Databricks
    # entendem e conseguem ler só a partição (o mês) que interessa.
    month_dir = RAW_DIR / f"month={args.month}"

    # IDEMPOTÊNCIA: rodar duas vezes deve dar o MESMO resultado.
    # Se a pasta do mês já existe (de uma execução anterior), apagamos
    # tudo antes de baixar de novo. Assim nunca sobra página velha
    # misturada com página nova. É o "DELETE do período antes do INSERT"
    # que você já faz em cargas.
    if month_dir.exists():
        shutil.rmtree(month_dir)

    # Cria a pasta. parents=True cria também as pastas "de cima" que
    # faltarem (data/, data/raw/, ...), como o "mkdir -p" do Terminal.
    month_dir.mkdir(parents=True)

    # --- 3. Buscar página por página até acabar --------------------------
    # Três variáveis de controle, criadas numa linha só:
    #   offset = quantas linhas já pulamos (começa em 0)
    #   page   = número da página atual (começa em 0)
    #   total  = quantas linhas recebemos ao todo
    offset, page, total = 0, 0, 0

    # "while True" = repetir PARA SEMPRE... até um "break" mandar parar.
    # É como um LOOP ... EXIT WHEN ... END LOOP do PL/SQL.
    while True:
        rows = fetch_page(start, end, offset)

        # Página vazia: não há mais nada para buscar. Sai do loop.
        # ("not rows" é verdadeiro quando a lista está vazia.)
        if not rows:
            break

        # Salva a página num arquivo (NOVO no bloco 4).
        # {page:04d} escreve o número com 4 dígitos e zeros à esquerda:
        # 0 → "0000", 1 → "0001". Assim os arquivos ficam em ordem certa
        # quando listados (sem isso, "page_10" viria antes de "page_2").
        page_file = month_dir / f"page_{page:04d}.json"
        # json.dumps transforma a lista Python de volta em texto JSON,
        # e write_text grava esse texto no arquivo.
        page_file.write_text(json.dumps(rows))

        # "+=" soma e guarda: total = total + len(rows).
        total += len(rows)
        # {len(rows):,} formata o número com separador de milhar: 50,000.
        print(f"  página {page}: {len(rows):,} linhas (total {total:,})")

        # Se a página veio MENOR que o tamanho cheio, era a última.
        # Saímos já, sem gastar mais uma chamada à API só para receber vazio.
        if len(rows) < PAGE_SIZE:
            break

        # Prepara a próxima volta: pula mais 50 mil linhas.
        offset += PAGE_SIZE
        page += 1

    print(f"Raw: {total:,} linhas no mês {args.month}, salvas em {month_dir}")

    # --- 4. Converter o raw em Parquet (NOVO no bloco 5) ------------------
    to_parquet(args.month, month_dir)


# -----------------------------------------------------------------------------
# PONTO DE ENTRADA
# Esta condição é verdadeira só quando o arquivo é EXECUTADO diretamente
# (python -m ...), e falsa quando ele é apenas IMPORTADO por outro arquivo.
# Assim, importar o arquivo não dispara o download sem querer.
# É um padrão que você verá em quase todo script Python.
# -----------------------------------------------------------------------------
if __name__ == "__main__":
    main()
