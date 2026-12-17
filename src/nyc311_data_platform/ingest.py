# =============================================================================
# ingest.py — baixa chamados do NYC 311 da API pública da prefeitura de NY.
#
# Como rodar (sempre a partir da pasta do projeto):
#     uv run python -m nyc311_data_platform.ingest
#
# Estamos construindo este arquivo em blocos:
#   BLOCO 1: provar que conseguimos conversar com a API e trazer 5 linhas.
#   BLOCO 2: filtrar só os chamados de um mês (ex.: novembro/2026).
# =============================================================================


# -----------------------------------------------------------------------------
# IMPORTS
# "import" traz para o nosso arquivo código que outra pessoa já escreveu.
# É como adicionar uma referência a uma biblioteca antes de usá-la.
# -----------------------------------------------------------------------------

# date: tipo de DATA que já vem com o Python (biblioteca padrão, nada a instalar).
# "from datetime import date" = do módulo datetime, traga só o "date".
from datetime import date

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

# Mês que queremos baixar, no formato "AAAA-MM".
# (Por enquanto fixo aqui; num bloco futuro vamos passá-lo pelo comando.)
MONTH = "2026-11"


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
    # Chama a função acima e guarda o par de datas em start e end.
    start, end = month_range(MONTH)
    print(f"Período: de {start} até antes de {end}")

    # params: os parâmetros da consulta, num DICIONÁRIO.
    # Dicionário = pares "chave": valor entre chaves { }. Parecido com um JSON.
    # O requests transforma isso em "?$limit=5&$where=..." na URL,
    # exatamente como o --data-urlencode fazia no curl.
    params = {
        # $where = o WHERE da consulta. As aspas simples em volta das datas
        # são exigidas pela API, igual a uma data literal em SQL.
        "$where": f"created_date >= '{start}' AND created_date < '{end}'",
        "$limit": 5,  # só 5 linhas: ainda estamos testando
        # Mudamos para ASC (crescente): as 5 PRIMEIRAS do mês. Se o filtro
        # estiver certo, todas devem ser de 01/11 logo após a meia-noite.
        "$order": "created_date ASC",
    }

    # Faz a chamada HTTP GET (o mesmo tipo de pedido que um navegador faz).
    # timeout=60: se a API não responder em 60 segundos, desiste com erro,
    # em vez de ficar travado para sempre.
    response = requests.get(API_URL, params=params, timeout=60)

    # Se a API devolveu erro (ex.: 404 não encontrado, 500 erro no servidor),
    # esta linha interrompe o script e mostra o erro. Sem ela, o script
    # seguiria em frente com uma resposta inválida, sem você perceber.
    response.raise_for_status()

    # .json() converte o texto JSON da resposta em objetos Python:
    # a lista [ ] vira uma "list" e cada registro { } vira um "dict".
    rows = response.json()

    # len() conta quantos itens tem a lista.
    # O f antes das aspas cria uma "f-string": o que está entre { } é
    # substituído pelo valor. Ex.: f"{2 + 3}" vira "5".
    print(f"Recebemos {len(rows)} linhas da API.\n")

    # "for" percorre a lista, uma linha por vez (como um cursor no PL/SQL).
    # A cada volta, "row" é um dicionário com os campos de um chamado.
    for row in rows:
        # row.get("campo", "-") lê o campo; se ele não existir, usa "-".
        # Usamos .get porque a API OMITE campos vazios (lembra?).
        # Com row["campo"] o script quebraria quando o campo faltasse.
        print(
            row.get("unique_key", "-"),
            row.get("created_date", "-"),
            row.get("borough", "-"),
            row.get("complaint_type", "-"),
            sep=" | ",  # separa os valores com " | " na hora de imprimir
        )


# -----------------------------------------------------------------------------
# PONTO DE ENTRADA
# Esta condição é verdadeira só quando o arquivo é EXECUTADO diretamente
# (python -m ...), e falsa quando ele é apenas IMPORTADO por outro arquivo.
# Assim, importar o arquivo não dispara o download sem querer.
# É um padrão que você verá em quase todo script Python.
# -----------------------------------------------------------------------------
if __name__ == "__main__":
    main()
