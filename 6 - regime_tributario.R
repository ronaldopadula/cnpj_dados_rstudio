# 6 - Regime tributário (dados da ECF). Rode depois do script 4.
# Simples Nacional e MEI já estão na tabela "simples" da base do CNPJ.

source("1 - config.R")
source("funcoes_download.R")
library(DBI)

bancos <- sort(list.files(pattern = "^cnpj_\\d{4}-\\d{2}\\.db$"), decreasing = TRUE)
if (length(bancos) == 0) stop("Banco não encontrado. Rode o script 4.")

# ---- Download -------------------------------------------------------------
destino <- file.path(dir_download, "ecf")
dir.create(destino, recursive = TRUE, showWarnings = FALSE)
zips <- paste0(c("entidades-lucro-real", "entidades-lucro-presumido",
                 "entidades-lucro-arbitrado", "entidades-imunes-e-isentas"), ".zip")
necessarios <- c(zips, "renuncia-irpj-csll-ecf.csv",
                 sub("\\.(zip|csv)$", "-dicionario.csv",
                     c(zips, "renuncia-irpj-csll-ecf.csv")))

remotos <- listar(token_ecf)
faltam <- setdiff(necessarios, remotos$nome)
if (length(faltam) > 0) stop("Arquivos não encontrados: ", paste(faltam, collapse = ", "))
for (nome in necessarios) {
  message("Baixando ", nome)
  baixar(token_ecf, nome, destino, remotos$tamanho[remotos$nome == nome])
}

# ---- Leitura --------------------------------------------------------------
# Separador e codificação variam entre os arquivos: são detectados em cada um.
detectar <- function(arquivo) {
  con <- file(arquivo, "r")
  on.exit(close(con))
  cabecalho <- readLines(con, n = 1, warn = FALSE)
  # Percorre o arquivo inteiro: um acento em latin1 pode estar só no final.
  utf8 <- validUTF8(cabecalho)
  while (utf8 && length(linhas <- readLines(con, n = 100000, warn = FALSE)) > 0) {
    utf8 <- all(validUTF8(linhas))
  }
  qtd <- vapply(c("|", ";", ","), function(s)
    lengths(regmatches(cabecalho, gregexpr(s, cabecalho, fixed = TRUE, useBytes = TRUE))),
    numeric(1))
  list(separador = names(which.max(qtd)),
       codificacao = if (utf8) "UTF-8" else "latin1")
}

# Lê um CSV em blocos e entrega cada bloco (tudo texto) para a função gravar.
ler_blocos <- function(arquivo, gravar) {
  d <- detectar(arquivo)
  readr::read_delim_chunked(
    arquivo,
    readr::SideEffectChunkCallback$new(function(bloco, pos) {
      bloco <- as.data.frame(bloco)
      names(bloco) <- tolower(gsub("[^A-Za-z0-9_]", "", names(bloco)))
      gravar(bloco)
    }),
    delim = d$separador, chunk_size = 200000,
    col_types = readr::cols(.default = "c"),
    locale = readr::locale(encoding = d$codificacao),
    na = character(), progress = FALSE)
}

# Remove a pontuação do CNPJ e acrescenta o CNPJ básico (8 posições).
normalizar_cnpj <- function(bloco, arquivo) {
  bloco$cnpj <- toupper(gsub("[./ -]", "", bloco$cnpj))
  if (any(nchar(bloco$cnpj) != 14)) {
    warning(basename(arquivo), ": há CNPJ com tamanho diferente de 14.")
  }
  bloco$cnpj_basico <- substr(bloco$cnpj, 1, 8)
  bloco
}

# Extrai um zip para uma pasta própria e devolve os CSVs.
extrair <- function(zip_arquivo) {
  pasta <- file.path(dir_unzip, "ecf", sub("\\.zip$", "", zip_arquivo))
  unlink(pasta, recursive = TRUE)
  dir.create(pasta, recursive = TRUE)
  zip::unzip(file.path(destino, zip_arquivo), exdir = pasta)
  list.files(pasta, pattern = "\\.csv$", ignore.case = TRUE,
             recursive = TRUE, full.names = TRUE)
}

gravar_tabela <- function(conn, tabela, bloco) {
  if (!dbExistsTable(conn, tabela)) {
    dbCreateTable(conn, tabela, bloco)
  } else {
    # Acrescenta colunas que só apareçam em arquivos de outros anos.
    for (coluna in setdiff(names(bloco), dbListFields(conn, tabela))) {
      tipo <- if (is.numeric(bloco[[coluna]])) "REAL" else "TEXT"
      dbExecute(conn, sprintf("ALTER TABLE %s ADD COLUMN %s %s", tabela, coluna, tipo))
    }
  }
  dbAppendTable(conn, tabela, bloco)
}

# ---- Carga ----------------------------------------------------------------
conn <- dbConnect(RSQLite::SQLite(), bancos[1])

# Tudo em uma transação: se algo falhar, o banco fica como estava.
invisible(dbWithTransaction(conn, {
  for (tabela in c("ecf_regime", "ecf_imunes_isentas", "ecf_renuncia")) {
    dbExecute(conn, paste("DROP TABLE IF EXISTS", tabela))
  }

  message("Carregando ecf_regime")
  for (z in zips[1:3]) {
    for (arquivo in extrair(z)) {
      ler_blocos(arquivo, function(bloco)
        gravar_tabela(conn, "ecf_regime", normalizar_cnpj(bloco, arquivo)))
    }
  }
  # Formas mistas aparecem em mais de um arquivo: remove as repetições.
  dbExecute(conn, "DELETE FROM ecf_regime WHERE rowid NOT IN (
    SELECT MIN(rowid) FROM ecf_regime
    GROUP BY ano, cnpj, cnpj_da_scp, forma_de_tributacao)")

  message("Carregando ecf_imunes_isentas")
  for (arquivo in extrair(zips[4])) {
    ler_blocos(arquivo, function(bloco)
      gravar_tabela(conn, "ecf_imunes_isentas", normalizar_cnpj(bloco, arquivo)))
  }

  message("Carregando ecf_renuncia")
  renuncia <- file.path(destino, "renuncia-irpj-csll-ecf.csv")
  texto <- c("cnpj", "razao_social", "cod_scp", "dt_ini", "dt_fin", "forma_trib",
             "forma_apur", "qualif_pj", "sit_especial", "cnae", "cod_nat",
             "f0000_ano")
  ler_blocos(renuncia, function(bloco) {
    for (coluna in setdiff(names(bloco), texto)) { # valores em reais
      valor <- gsub(".", "", bloco[[coluna]], fixed = TRUE)
      bloco[[coluna]] <- as.numeric(sub(",", ".", valor, fixed = TRUE))
    }
    gravar_tabela(conn, "ecf_renuncia", normalizar_cnpj(bloco, renuncia))
  })

  for (tabela in c("ecf_regime", "ecf_imunes_isentas", "ecf_renuncia")) {
    dbExecute(conn, sprintf("CREATE INDEX idx_%s_basico ON %s (cnpj_basico)",
                            tabela, tabela))
  }
}))

for (tabela in c("ecf_regime", "ecf_imunes_isentas", "ecf_renuncia")) {
  message(tabela, ": ", dbGetQuery(conn, paste("SELECT COUNT(*) FROM", tabela))[[1]],
          " linhas")
}

# ---- Exemplo: regime das empresas públicas e mistas do RJ ------------------
regime_estatais_RJ <- dbGetQuery(conn, "
  SELECT em.cnpj_basico, em.razao_social,
         s.opcao_pelo_simples, s.opcao_mei,
         r.ano, r.cnpj, r.forma_de_tributacao
  FROM empresas em
  LEFT JOIN simples s ON s.cnpj_basico = em.cnpj_basico
  LEFT JOIN ecf_regime r ON r.cnpj_basico = em.cnpj_basico
  WHERE em.natureza_juridica IN ('2011', '2038')
    AND EXISTS (SELECT 1 FROM estabelecimentos e
                WHERE e.cnpj_basico = em.cnpj_basico AND e.uf = 'RJ')
  ORDER BY em.razao_social, r.ano")

write.csv2(regime_estatais_RJ, "regime_estatais_RJ.csv", row.names = FALSE,
           fileEncoding = "UTF-8")

dbDisconnect(conn)
