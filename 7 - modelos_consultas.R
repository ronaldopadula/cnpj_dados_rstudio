# 7 - Modelos de consultas. Rode depois dos scripts 4 e 6.
# Datas são texto AAAAMMDD; códigos são texto (use aspas).

library(DBI)

bancos <- sort(list.files(pattern = "^cnpj_\\d{4}-\\d{2}\\.db$"), decreasing = TRUE)
if (length(bancos) == 0) stop("Banco não encontrado. Rode o script 4.")
conn <- dbConnect(RSQLite::SQLite(), bancos[1], flags = RSQLite::SQLITE_RO)

# ---- Parâmetros: altere aqui -----------------------------------------------
uf <- "RJ"
municipio <- "MARICA"  # conferir: SELECT * FROM municipio WHERE descricao LIKE 'MARIC%'
cnpjs <- c("00000000000191")  # 14 posições, sem pontuação

cod <- dbGetQuery(conn, "SELECT codigo FROM municipio WHERE descricao = ?",
                  params = list(municipio))$codigo
if (length(cod) != 1) stop("Município não encontrado: ", municipio)
local <- list(uf, cod)
ativos <- "e.uf = ? AND e.municipio = ? AND e.situacao_cadastral = '02'"

# 1. Atividades econômicas mais frequentes no município
atividades <- dbGetQuery(conn, paste("
  SELECT e.cnae_fiscal_principal AS cnae, c.descricao, COUNT(*) AS estabelecimentos
  FROM estabelecimentos e
  LEFT JOIN cnae c ON c.codigo = e.cnae_fiscal_principal
  WHERE", ativos, "
  GROUP BY e.cnae_fiscal_principal, c.descricao
  ORDER BY estabelecimentos DESC LIMIT 20"), params = local)

# 2. Aberturas por ano (dos estabelecimentos hoje registrados no município)
aberturas <- dbGetQuery(conn, "
  SELECT substr(data_inicio_atividade, 1, 4) AS ano, COUNT(*) AS abertos,
         SUM(situacao_cadastral = '02') AS ainda_ativos
  FROM estabelecimentos
  WHERE uf = ? AND municipio = ?
  GROUP BY ano ORDER BY ano", params = local)

# 3. Perfil das matrizes ativas: MEI, Simples e demais
perfil <- dbGetQuery(conn, paste("
  SELECT CASE WHEN s.opcao_mei = 'S' THEN 'MEI'
              WHEN s.opcao_pelo_simples = 'S' THEN 'Simples Nacional'
              ELSE 'Fora do Simples' END AS grupo,
         COUNT(*) AS empresas
  FROM estabelecimentos e
  LEFT JOIN simples s ON s.cnpj_basico = e.cnpj_basico
  WHERE e.identificador_matriz_filial = '1' AND", ativos, "
  GROUP BY grupo ORDER BY empresas DESC"), params = local)

# 4. Possíveis fornecedores de alimentos no município
#    CNAE 01 (agropecuária), 10 (alimentos) e 463 (atacado de alimentos)
fornecedores <- dbGetQuery(conn, paste("
  SELECT e.cnpj_basico || e.cnpj_ordem || e.cnpj_dv AS cnpj, em.razao_social,
         c.descricao AS atividade, e.bairro, e.correio_eletronico
  FROM estabelecimentos e
  JOIN empresas em ON em.cnpj_basico = e.cnpj_basico
  LEFT JOIN cnae c ON c.codigo = e.cnae_fiscal_principal
  WHERE", ativos, "
    AND (e.cnae_fiscal_principal LIKE '01%'
      OR e.cnae_fiscal_principal LIKE '10%'
      OR e.cnae_fiscal_principal LIKE '463%')
  ORDER BY em.razao_social"), params = local)

# Para as consultas por CNPJ
marcas <- paste(rep("?", length(cnpjs)), collapse = ", ")

# 5. Ficha cadastral de uma lista de CNPJs
ficha <- dbGetQuery(conn, sprintf("
  SELECT e.cnpj_basico || e.cnpj_ordem || e.cnpj_dv AS cnpj, em.razao_social,
         e.situacao_cadastral, e.data_situacao_cadastral,
         mo.descricao AS motivo, e.data_inicio_atividade,
         n.descricao AS natureza_juridica, c.descricao AS atividade,
         em.capital_social, s.opcao_pelo_simples, s.opcao_mei
  FROM estabelecimentos e
  JOIN empresas em ON em.cnpj_basico = e.cnpj_basico
  LEFT JOIN motivo mo ON mo.codigo = e.motivo_situacao_cadastral
  LEFT JOIN natju n ON n.codigo = em.natureza_juridica
  LEFT JOIN cnae c ON c.codigo = e.cnae_fiscal_principal
  LEFT JOIN simples s ON s.cnpj_basico = e.cnpj_basico
  WHERE e.cnpj_basico IN (%s)
    AND e.cnpj_basico || e.cnpj_ordem || e.cnpj_dv IN (%s)", marcas, marcas),
  params = as.list(c(substr(cnpjs, 1, 8), cnpjs)))

# 6. Regime tributário por ano (ECF) das mesmas empresas
regime <- dbGetQuery(conn, sprintf("
  SELECT cnpj_basico, ano, cnpj, forma_de_tributacao
  FROM ecf_regime WHERE cnpj_basico IN (%s)
  ORDER BY cnpj_basico, ano", marcas), params = as.list(substr(cnpjs, 1, 8)))

# 7. Sócios em comum entre as empresas da lista.
#    É apenas um indício: o CPF é mascarado e pode haver coincidência.
socios_comuns <- dbGetQuery(conn, sprintf("
  SELECT nome_socio_razao_social, cpf_cnpj_socio,
         COUNT(DISTINCT cnpj_basico) AS empresas,
         GROUP_CONCAT(DISTINCT cnpj_basico) AS cnpjs_basicos
  FROM socios WHERE cnpj_basico IN (%s)
  GROUP BY nome_socio_razao_social, cpf_cnpj_socio
  HAVING COUNT(DISTINCT cnpj_basico) > 1", marcas),
  params = as.list(substr(cnpjs, 1, 8)))

# Exportar (troque o objeto e o nome do arquivo)
write.csv2(fornecedores, "fornecedores.csv", row.names = FALSE, fileEncoding = "UTF-8")

dbDisconnect(conn)
