# 5 - Exemplos de consultas. Os códigos são texto: use aspas no SQL.

library(DBI)

bancos <- sort(list.files(pattern = "^cnpj_\\d{4}-\\d{2}\\.db$"), decreasing = TRUE)
if (length(bancos) == 0) stop("Banco não encontrado. Rode o script 4.")
conn <- dbConnect(RSQLite::SQLite(), bancos[1], flags = RSQLite::SQLITE_RO)

dbListTables(conn)
dbListFields(conn, "estabelecimentos")
dbGetQuery(conn, "SELECT * FROM empresas LIMIT 10")

# Estabelecimentos ativos de um município, pelo nome
ativos_municipio <- dbGetQuery(conn, "
  SELECT e.cnpj_basico || e.cnpj_ordem || e.cnpj_dv AS cnpj,
         em.razao_social, e.nome_fantasia, c.descricao AS atividade_principal
  FROM municipio m
  JOIN estabelecimentos e ON e.uf = ? AND e.municipio = m.codigo
  JOIN empresas em ON em.cnpj_basico = e.cnpj_basico
  LEFT JOIN cnae c ON c.codigo = e.cnae_fiscal_principal
  WHERE m.descricao = ? AND e.situacao_cadastral = '02'",
  params = list("RJ", "MARICA"))

# Empresas públicas (2011) e sociedades de economia mista (2038) no RJ
estatais_RJ <- dbGetQuery(conn, "
  SELECT e.cnpj_basico || e.cnpj_ordem || e.cnpj_dv AS cnpj,
         em.razao_social, n.descricao AS natureza_juridica, em.capital_social,
         m.descricao AS municipio, e.situacao_cadastral
  FROM empresas em
  JOIN estabelecimentos e ON e.cnpj_basico = em.cnpj_basico
  JOIN natju n ON n.codigo = em.natureza_juridica
  LEFT JOIN municipio m ON m.codigo = e.municipio
  WHERE e.uf = 'RJ' AND em.natureza_juridica IN ('2011', '2038')")

# Quadro societário das estatais acima
socios_estatais <- dbGetQuery(conn, "
  SELECT s.cnpj_basico, s.nome_socio_razao_social, q.descricao AS qualificacao,
         s.data_entrada_sociedade
  FROM socios s
  LEFT JOIN qualsocio q ON q.codigo = s.qualificacao_socio
  WHERE s.cnpj_basico = ?",
  params = list(substr(estatais_RJ$cnpj, 1, 8)))

# Exporta no padrão brasileiro (separador ";" e vírgula decimal)
write.csv2(estatais_RJ, "estatais_RJ.csv", row.names = FALSE, fileEncoding = "UTF-8")

dbDisconnect(conn)
