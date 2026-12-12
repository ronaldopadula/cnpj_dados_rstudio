# 1 - Configurações. Os demais scripts carregam este arquivo automaticamente.

# Compartilhamento público da Receita Federal (WebDAV).
# Página para navegar:
# https://arquivos.receitafederal.gov.br/index.php/s/YggdBLfdninEJX9
# Se a Receita trocar o link, atualize o token (o código ao final do endereço).
token_receita <- "YggdBLfdninEJX9"
# Compartilhamento da ECF (regime tributário):
# https://arquivos.receitafederal.gov.br/index.php/s/MPPfFit7g7zdA8C
token_ecf <- "MPPfFit7g7zdA8C"

url_webdav <- "https://arquivos.receitafederal.gov.br/public.php/webdav/"

# Competência no formato "AAAA-MM". NULL = a mais recente disponível.
competencia <- NULL

dir_download <- "download"
dir_unzip <- "unzip"

# TRUE apaga cada CSV depois de carregado no banco (economiza muito disco).
apagar_csv_apos_carga <- FALSE

# Arquivos que uma competência completa deve ter.
arquivos_esperados <- c(
  paste0(rep(c("Empresas", "Estabelecimentos", "Socios"), each = 10), 0:9, ".zip"),
  paste0(c("Cnaes", "Motivos", "Municipios", "Naturezas", "Paises",
           "Qualificacoes", "Simples"), ".zip")
)

# Competência mais recente já existente em uma pasta local.
competencia_local <- function(pasta) {
  if (!is.null(competencia)) return(competencia)
  meses <- grep("^\\d{4}-\\d{2}$", list.files(pasta), value = TRUE)
  if (length(meses) == 0) {
    stop("Nenhuma competência encontrada em '", pasta, "'. Rode o passo anterior.")
  }
  max(meses)
}
