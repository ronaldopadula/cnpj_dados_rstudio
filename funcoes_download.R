# Funções de acesso ao compartilhamento da Receita (usadas pelos scripts 2 e 6).

novo_handle <- function(token, ...) {
  curl::new_handle(userpwd = paste0(token, ":"), httpauth = 1, failonerror = TRUE,
                   connecttimeout = 60, ...)
}

# Lista o conteúdo de uma pasta: nome e tamanho de cada item.
listar <- function(token, caminho = "") {
  h <- novo_handle(token, customrequest = "PROPFIND")
  curl::handle_setheaders(h, Depth = "1")
  resposta <- curl::curl_fetch_memory(paste0(url_webdav, caminho), handle = h)
  xml <- xml2::read_xml(resposta$content)
  ns <- c(d = "DAV:")
  itens <- xml2::xml_find_all(xml, ".//d:response", ns)
  href <- xml2::xml_text(xml2::xml_find_first(itens, ".//d:href", ns))
  tamanho <- xml2::xml_text(xml2::xml_find_first(itens, ".//d:getcontentlength", ns))
  data.frame(nome = basename(utils::URLdecode(href)),
             tamanho = as.numeric(tamanho))[-1, ] # o 1º item é a própria pasta
}

baixar <- function(token, caminho, destino, tamanho, tentativas = 5) {
  nome <- basename(caminho)
  final <- file.path(destino, nome)
  parcial <- paste0(final, ".part")
  if (file.exists(final) && file.size(final) == tamanho) return(invisible(TRUE))

  for (i in seq_len(tentativas)) {
    if (file.exists(parcial) && file.size(parcial) > tamanho) unlink(parcial)
    if (!file.exists(parcial) || file.size(parcial) < tamanho) {
      r <- tryCatch(
        curl::multi_download(
          paste0(url_webdav, caminho), parcial, resume = TRUE,
          userpwd = paste0(token, ":"), httpauth = 1, failonerror = TRUE,
          connecttimeout = 60, low_speed_limit = 1000, low_speed_time = 120),
        error = function(e) message(conditionMessage(e)))
      if (!is.null(r) && !isTRUE(r$success)) message(r$error)
    }
    if (file.exists(parcial) && file.size(parcial) == tamanho) {
      unlink(final)
      file.rename(parcial, final)
      return(invisible(TRUE))
    }
    message(nome, ": download incompleto (tentativa ", i, " de ", tentativas, ").")
    Sys.sleep(5 * i)
  }
  stop("Não foi possível baixar ", nome, ". Rode o script novamente para retomar.")
}
