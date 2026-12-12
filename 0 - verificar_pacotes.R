# 0 - Verifica as bibliotecas necessárias. Este script NÃO instala nada:
# se faltar alguma, ele mostra o comando de instalação.

pacotes <- c("curl", "xml2", "zip", "readr", "DBI", "RSQLite")
faltando <- pacotes[!vapply(pacotes, requireNamespace, logical(1), quietly = TRUE)]

if (length(faltando) == 0) {
  message("Todas as bibliotecas estão instaladas.")
} else {
  message("Bibliotecas ausentes: ", paste(faltando, collapse = ", "))
  message("Rode no console:\n\n  install.packages(c(",
          paste0("\"", faltando, "\"", collapse = ", "), "))\n")
}

# Não é preciso instalar o SQLite: o pacote RSQLite já o traz embutido.
# No Ubuntu, o pacote curl pode exigir: sudo apt install libcurl4-openssl-dev
