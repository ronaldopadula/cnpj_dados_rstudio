# Base de dados CNPJ da Receita Federal em SQLite com R
Criação de banco de dados em SQLite com os dados do CNPJ da Receita Federal do Brasil, feito em R Programming

Os scripts são executados em sequência, a partir do projeto `cnpj_dados.Rproj`:

| Arquivo | O que faz |
|---|---|
| `0 - verificar_pacotes.R` | Verifica as bibliotecas e mostra o comando de instalação (não instala) |
| `1 - config.R` | Link da Receita, competência, pastas e opções (carregado pelos demais) |
| `2 - download.R` | Baixa a competência mais recente completa; retoma downloads interrompidos |
| `3 - unzip.R` | Descompacta e confere o tamanho dos arquivos |
| `4 - database.R` | Cria o banco `cnpj_AAAA-MM.db`, com índices |
| `5 - consultas.R` | Exemplos de consultas e exportação em CSV |
| `6 - regime_tributario.R` | Baixa os dados da ECF e os grava no mesmo banco |
| `7 - modelos_consultas.R` | Modelos de consulta: perfil do município, fornecedores, ficha cadastral, regime e sócios em comum |
| `funcoes_download.R` | Funções de download usadas pelos scripts 2 e 6 |

![Fluxo de execução dos scripts](docs/fluxo.png)

# Fonte dos dados

* Arquivos: https://arquivos.receitafederal.gov.br/index.php/s/YggdBLfdninEJX9
* Dicionário de dados: https://www.gov.br/receitafederal/dados/cnpj-metadados.pdf
* Regime tributário (ECF): https://arquivos.receitafederal.gov.br/index.php/s/MPPfFit7g7zdA8C

# Antes de rodar

* Não é preciso instalar o SQLite: o pacote `RSQLite` já o inclui.
* Reserve bastante espaço em disco. Só os arquivos compactados somam cerca de 7 GB
  (competência 2026-11); somados aos CSVs e ao banco, o total é várias vezes maior.
  Para economizar, use `apagar_csv_apos_carga <- TRUE` em `1 - config.R`.
* O download e a carga são demorados.

# Observações sobre os dados

* Todos os códigos são gravados como texto (preserva zeros à esquerda e aceita o
  CNPJ alfanumérico). Apenas `capital_social` é numérico.
* Datas permanecem no formato `AAAAMMDD`.
* O CPF dos sócios é publicado já descaracterizado pela Receita.

# Tabelas geradas:

Verificar a estrutura dos dados no arquivo: [NOVOLAYOUTDOSDADOSABERTOSDOCNPJ.pdf](https://github.com/ronaldopadula/cnpj_dados_rstudio/files/7333771/NOVOLAYOUTDOSDADOSABERTOSDOCNPJ.pdf)


As tabelas são:

* empresas: dados cadastrais da empresa em nível de matriz;
* estabelecimentos: dados analíticos da empresa por unidade / estabelecimento (telefones, endereço, filial, etc);
* socios: dados cadastrais dos sócios das empresas;
* simples: dados de MEI e Simples Nacional;
* cnae: código e descrição dos CNAEs;
* qualsocio: tabela de qualificação das pessoas físicas - sócios, responsável e representante legal;
* natju: tabela de naturezas jurídicas - código e descrição;
* motivo: tabela de motivos da situação cadastral - código e descrição;
* pais: tabela de países - código e descrição;
* municipio: tabela de municípios - código e descrição.

O banco não declara chaves estrangeiras; o diagrama abaixo mostra como relacionar as tabelas nas consultas.

![Modelo de dados do banco](docs/modelo_dados.png)

Alguns códigos podem não ter descrição na tabela de domínio (na competência 2026-11 foi visto, em amostra, o código `36` de qualificação do responsável). Use `LEFT JOIN` para não perder registros.

# Regime tributário

Rode o `6 - regime_tributario.R` depois do script 4 (e novamente sempre que recriar o banco).

* `simples` (base do CNPJ): opção pelo Simples Nacional e MEI.
* `ecf_regime`: ano, CNPJ e forma de tributação (Lucro Real, Presumido, Arbitrado e mistas).
* `ecf_imunes_isentas`: entidades imunes e isentas do IRPJ.
* `ecf_renuncia`: valores declarados de desoneração de IRPJ/CSLL.

Os anos cobertos variam por arquivo; consulte os dicionários publicados na mesma pasta.
A ausência de um CNPJ nas tabelas da ECF não permite concluir qual é o seu regime.

Os diagramas são gerados por `python3 docs/gerar_diagramas.py` (requer Graphviz).
