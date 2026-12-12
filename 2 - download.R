# 2 - Baixa os arquivos zip da competência.
# Pode ser interrompido e executado de novo: retoma de onde parou.

source("1 - config.R")
source("funcoes_download.R")

# Escolhe a competência: a informada ou a mais recente que esteja completa.
meses <- if (!is.null(competencia)) competencia else
  sort(grep("^\\d{4}-\\d{2}$", listar(token_receita)$nome, value = TRUE), decreasing = TRUE)

mes <- NULL
for (m in meses) {
  arquivos <- listar(token_receita, paste0(m, "/"))
  faltam <- setdiff(arquivos_esperados, arquivos$nome)
  if (length(faltam) == 0) {
    mes <- m
    break
  }
  message("Competência ", m, " incompleta (faltam ", length(faltam), " arquivos).")
}
if (is.null(mes)) stop("Nenhuma competência completa encontrada.")

arquivos <- arquivos[arquivos$nome %in% arquivos_esperados, ]
destino <- file.path(dir_download, mes)
dir.create(destino, recursive = TRUE, showWarnings = FALSE)
message("Competência ", mes, ": ", nrow(arquivos), " arquivos, ",
        format(round(sum(arquivos$tamanho) / 1024^3, 1), decimal.mark = ","), " GB")

for (i in seq_len(nrow(arquivos))) {
  message("[", i, "/", nrow(arquivos), "] ", arquivos$nome[i])
  baixar(token_receita, paste0(mes, "/", arquivos$nome[i]), destino, arquivos$tamanho[i])
}
message("Download concluído em ", destino)
