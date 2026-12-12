# 4 - Cria o banco SQLite cnpj_AAAA-MM.db.
# Os arquivos são lidos em blocos, para não estourar a memória.
# Todos os códigos são gravados como TEXTO: preserva zeros à esquerda e
# aceita o CNPJ alfanumérico (em emissão desde julho de 2026).

source("1 - config.R")
library(DBI)

mes <- competencia_local(dir_unzip)
banco <- paste0("cnpj_", mes, ".db")
banco_parcial <- paste0(banco, ".parcial")
linhas_por_bloco <- 200000

# Colunas conforme https://www.gov.br/receitafederal/dados/cnpj-metadados.pdf
dominio <- c("codigo", "descricao")
tabelas <- list(
  empresas = list(prefixo = "Empresas", colunas = c(
    "cnpj_basico", "razao_social", "natureza_juridica",
    "qualificacao_responsavel", "capital_social", "porte_empresa",
    "ente_federativo_responsavel")),
  estabelecimentos = list(prefixo = "Estabelecimentos", colunas = c(
    "cnpj_basico", "cnpj_ordem", "cnpj_dv", "identificador_matriz_filial",
    "nome_fantasia", "situacao_cadastral", "data_situacao_cadastral",
    "motivo_situacao_cadastral", "nome_cidade_exterior", "pais",
    "data_inicio_atividade", "cnae_fiscal_principal", "cnae_fiscal_secundaria",
    "tipo_logradouro", "logradouro", "numero", "complemento", "bairro", "cep",
    "uf", "municipio", "ddd_1", "telefone_1", "ddd_2", "telefone_2", "ddd_fax",
    "fax", "correio_eletronico", "situacao_especial", "data_situacao_especial")),
  socios = list(prefixo = "Socios", colunas = c(
    "cnpj_basico", "identificador_socio", "nome_socio_razao_social",
    "cpf_cnpj_socio", "qualificacao_socio", "data_entrada_sociedade", "pais",
    "representante_legal", "nome_do_representante",
    "qualificacao_representante_legal", "faixa_etaria")),
  simples = list(prefixo = "Simples", colunas = c(
    "cnpj_basico", "opcao_pelo_simples", "data_opcao_simples",
    "data_exclusao_simples", "opcao_mei", "data_opcao_mei",
    "data_exclusao_mei")),
  cnae      = list(prefixo = "Cnaes",         colunas = dominio),
  motivo    = list(prefixo = "Motivos",       colunas = dominio),
  municipio = list(prefixo = "Municipios",    colunas = dominio),
  natju     = list(prefixo = "Naturezas",     colunas = dominio),
  pais      = list(prefixo = "Paises",        colunas = dominio),
  qualsocio = list(prefixo = "Qualificacoes", colunas = dominio)
)

avisos <- character()

carregar_arquivo <- function(conn, tabela, colunas, arquivo) {
  inseridas <- 0
  gravar <- function(bloco, pos) {
    bloco <- as.data.frame(bloco)
    if (tabela == "empresas") {
      bloco$capital_social <- as.numeric(sub(",", ".", bloco$capital_social, fixed = TRUE))
    }
    dbAppendTable(conn, tabela, bloco)
    inseridas <<- inseridas + nrow(bloco)
  }
  latin1 <- readr::locale(encoding = "latin1")

  # Confere o número de colunas antes de carregar.
  primeira <- readr::read_delim(arquivo, delim = ";", col_names = FALSE, n_max = 1,
                                col_types = readr::cols(.default = "c"),
                                locale = latin1, show_col_types = FALSE)
  if (ncol(primeira) != length(colunas)) {
    stop(arquivo, ": esperadas ", length(colunas), " colunas, encontradas ",
         ncol(primeira), ". O layout da Receita pode ter mudado.")
  }

  withCallingHandlers(
    readr::read_delim_chunked(
      arquivo, readr::SideEffectChunkCallback$new(gravar), delim = ";",
      chunk_size = linhas_por_bloco, col_names = colunas,
      col_types = readr::cols(.default = "c"), locale = latin1,
      na = character(), trim_ws = FALSE, escape_backslash = FALSE,
      escape_double = TRUE, progress = FALSE),
    warning = function(w) {
      avisos <<- c(avisos, paste(basename(arquivo), "-", conditionMessage(w)))
      invokeRestart("muffleWarning")
    })
  message("  ", basename(dirname(arquivo)), ": ",
          format(inseridas, big.mark = ".", decimal.mark = ",", scientific = FALSE), " linhas")
}

# Confere se há arquivos para todas as tabelas antes de começar.
listar_csv <- function(prefixo) {
  pastas <- list.files(file.path(dir_unzip, mes), full.names = TRUE,
                       pattern = paste0("^", prefixo, "[0-9]?$"))
  list.files(pastas, full.names = TRUE)
}
esperadas <- sub("\\.zip$", "", arquivos_esperados)
pendentes <- esperadas[lengths(lapply(file.path(dir_unzip, mes, esperadas), list.files)) == 0]
if (length(pendentes) > 0) {
  stop("Sem CSV para: ", paste(pendentes, collapse = ", "), ". Rode o passo 3.")
}

# O banco é montado em um arquivo parcial e só renomeado se tudo der certo.
unlink(banco_parcial)
conn <- dbConnect(RSQLite::SQLite(), banco_parcial)
invisible(dbExecute(conn, "PRAGMA journal_mode = OFF"))
invisible(dbExecute(conn, "PRAGMA synchronous = OFF"))

for (tabela in names(tabelas)) {
  message("Carregando ", tabela)
  colunas <- tabelas[[tabela]]$colunas
  tipos <- ifelse(colunas == "capital_social", "REAL", "TEXT")
  dbExecute(conn, sprintf("CREATE TABLE %s (%s)", tabela,
                          paste(colunas, tipos, collapse = ", ")))
  for (arquivo in listar_csv(tabelas[[tabela]]$prefixo)) {
    dbWithTransaction(conn, carregar_arquivo(conn, tabela, colunas, arquivo))
    if (apagar_csv_apos_carga) unlink(arquivo)
  }
}

message("Criando índices (pode demorar)")
indices <- list(
  empresas = "cnpj_basico",
  estabelecimentos = c("cnpj_basico", "uf, municipio", "cnae_fiscal_principal"),
  socios = c("cnpj_basico", "nome_socio_razao_social"),
  simples = "cnpj_basico"
)
for (tabela in names(indices)) {
  for (i in seq_along(indices[[tabela]])) {
    dbExecute(conn, sprintf("CREATE INDEX idx_%s_%d ON %s (%s)",
                            tabela, i, tabela, indices[[tabela]][i]))
  }
}
for (tabela in c("cnae", "motivo", "municipio", "natju", "pais", "qualsocio")) {
  dbExecute(conn, sprintf("CREATE INDEX idx_%s ON %s (codigo)", tabela, tabela))
}

dbDisconnect(conn)
unlink(banco)
file.rename(banco_parcial, banco)
message("Banco criado: ", banco)

if (length(avisos) > 0) {
  writeLines(avisos, paste0("avisos_carga_", mes, ".txt"))
  message("ATENÇÃO: houve avisos de leitura. Veja avisos_carga_", mes, ".txt")
}
