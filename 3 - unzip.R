# 3 - Descompacta os arquivos e confere o tamanho de cada um.
# Usa o pacote zip: o utils::unzip pode truncar arquivos maiores que 4 GB.

source("1 - config.R")

mes <- competencia_local(dir_download)
zips <- file.path(dir_download, mes, arquivos_esperados)
if (!all(file.exists(zips))) {
  stop("Faltam arquivos em ", file.path(dir_download, mes), ". Rode o download.")
}

for (z in zips) {
  pasta <- file.path(dir_unzip, mes, sub("\\.zip$", "", basename(z)))
  conteudo <- zip::zip_list(z)
  extraidos <- file.path(pasta, conteudo$filename)
  completo <- function() {
    all(file.exists(extraidos)) && all(file.size(extraidos) == conteudo$uncompressed_size)
  }
  if (!completo()) {
    message("Descompactando ", basename(z))
    unlink(pasta, recursive = TRUE)
    dir.create(pasta, recursive = TRUE)
    zip::unzip(z, exdir = pasta)
    if (!completo()) stop("Arquivo extraído incompleto: ", basename(z))
  }
}
message("Descompactação concluída em ", file.path(dir_unzip, mes))
