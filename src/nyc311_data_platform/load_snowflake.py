# =============================================================================
# load_snowflake.py: leva o Parquet de um mês para o bronze do Snowflake.
#
# Como rodar (na pasta do projeto, depois do ingest):
#     uv run python -m nyc311_data_platform.load_snowflake --month 2026-11
#
# Caminho: Parquet no Mac -> PUT -> stage, pasta do mês -> COPY INTO -> bronze
#
# Entra como nyc311_load_prod, que só carrega (snowflake/16_load_user.sql).
#
# Pode rodar de novo: o arquivo que já está no stage não é reenviado, e o
# COPY INTO pula o que já carregou.
#
# Limite: se a prefeitura mudar um mês já carregado, este script ainda não
# troca as linhas antigas pelas novas.
# =============================================================================

import argparse
import os
from datetime import datetime
from pathlib import Path

import duckdb
import snowflake.connector

BRONZE_DIR = Path("data/bronze/nyc311")
STAGE = "@nyc311.bronze.nyc311_stage"
TABLE = "nyc311.bronze.service_requests"
KEY_FILE = Path.home() / ".snowflake" / "nyc311_load_prod_key.p8"


def connect() -> snowflake.connector.SnowflakeConnection:
    """Abre a conexão com o usuário de carga."""
    return snowflake.connector.connect(
        # O endereço da conta vem do Terminal, para não ficar público.
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user="nyc311_load_prod",
        private_key_file=str(KEY_FILE),
        role="nyc311_loader_prod",
        warehouse="nyc311_wh",
        # Encerra a sessão ao fechar. Sem dizer isso, o conector mostra um aviso.
        enable_server_session_keep_alive_auto_detection=False,
    )


def load_month(month: str) -> None:
    """Envia o arquivo do mês, carrega no bronze e confere a contagem."""
    # strptime dá erro se o texto não for um mês válido no formato AAAA-MM.
    datetime.strptime(month, "%Y-%m")

    # resolve() monta o caminho completo, que o PUT exige.
    # strict=True dá erro se o arquivo não existir.
    source = (BRONZE_DIR / f"nyc311_{month}.parquet").resolve(strict=True)

    # Uma pasta por mês no stage, no mesmo padrão do data/raw.
    folder = f"nyc311/month={month}"

    # "with" fecha a conexão no fim, mesmo se der erro no meio.
    with connect() as con, con.cursor() as cur:
        # 1. PUT: envia o arquivo. Parquet já é comprimido, por isso o false.
        cur.execute(
            f"put 'file://{source}' '{STAGE}/{folder}/' auto_compress = false"
        )
        print(f"Envio: {source.name} -> {folder}/")

        # 2. COPY INTO: lê só a pasta do mês e preenche as colunas de rastreio.
        cur.execute(f"""
            copy into {TABLE}
                from '{STAGE}/{folder}/'
                file_format = (format_name = 'nyc311.bronze.parquet_format')
                match_by_column_name = case_insensitive
                include_metadata = (
                    _source_file = metadata$filename,
                    _loaded_at = metadata$start_scan_time
                )
        """)
        # Sem arquivo novo, a resposta tem uma coluna só, com um aviso.
        # Com arquivo novo, tem uma linha por arquivo: nome, situação, linhas...
        for row in cur.fetchall():
            if len(row) == 1:
                print("Carga: nenhum arquivo novo")
            else:
                print(f"Carga: {row[1]}, {row[3]:,} linhas inseridas")

        # 3. Conferência: o bronze tem de ter as mesmas linhas do arquivo.
        cur.execute(
            f"select count(*) from {TABLE} where _source_file = %s",
            (f"{folder}/{source.name}",),
        )
        loaded = cur.fetchone()[0]

    expected = duckdb.sql(f"select count(*) from '{source}'").fetchall()[0][0]
    print(f"Conferência: arquivo {expected:,}, bronze {loaded:,}")
    if loaded != expected:
        # Termina com erro, para quem agendou a carga ficar sabendo.
        raise SystemExit("ERRO: as contagens são diferentes.")


def main() -> None:
    parser = argparse.ArgumentParser(description="Carrega um mês no Snowflake.")
    parser.add_argument("--month", required=True, help="Mês no formato AAAA-MM")
    load_month(parser.parse_args().month)


if __name__ == "__main__":
    main()
