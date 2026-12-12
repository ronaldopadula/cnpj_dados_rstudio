import subprocess
FONT='DejaVu Sans'
AZUL,VERDE,CINZA,LARANJA='#1F4E79','#2E6B46','#5F6B7A','#A0521D'

def tabela(nome, cor, campos, titulo_extra=''):
    linhas=''
    for c in campos:
        marca=''
        if c.startswith('*'): c=c[1:]; texto=f'<B>{c}</B>'
        else: texto=c
        porta=c.split(' ')[0]
        linhas+=f'<TR><TD PORT="{porta}" ALIGN="LEFT">{texto}</TD></TR>'
    return (f'{nome} [label=<<TABLE BORDER="1" COLOR="{cor}" CELLBORDER="0" CELLSPACING="0" CELLPADDING="4" BGCOLOR="white">'
            f'<TR><TD PORT="topo" BGCOLOR="{cor}"><FONT COLOR="white" POINT-SIZE="13"><B>{nome}</B></FONT>'
            f'{"<BR/><FONT COLOR=\"white\" POINT-SIZE=\"9\">"+titulo_extra+"</FONT>" if titulo_extra else ""}</TD></TR>{linhas}</TABLE>>];\n')

g=f'''digraph modelo {{
graph [rankdir=LR, splines=spline, nodesep=0.35, ranksep=2.2, dpi=130, bgcolor="white", fontname="{FONT}",
 labelloc=t, fontsize=20, label="Modelo de dados — banco cnpj_AAAA-MM.db\\nlinha cheia: uma empresa para N (ou 0..1) registros · tracejada: código → descrição\\n "];
node [shape=plain, fontname="{FONT}", fontsize=10];
edge [fontname="{FONT}", fontsize=9, color="#4A5568", arrowhead=none, arrowtail=none, penwidth=1.2];
'''
g+=tabela('empresas',AZUL,['*cnpj_basico','razao_social','*natureza_juridica','*qualificacao_responsavel','capital_social','porte_empresa','ente_federativo_responsavel'],'base do CNPJ')
g+=tabela('estabelecimentos',AZUL,['*cnpj_basico','cnpj_ordem','cnpj_dv','identificador_matriz_filial','nome_fantasia','situacao_cadastral','data_situacao_cadastral','*motivo_situacao_cadastral','nome_cidade_exterior','*pais','data_inicio_atividade','*cnae_fiscal_principal','cnae_fiscal_secundaria','tipo_logradouro','logradouro','numero','complemento','bairro','cep','uf','*municipio','ddd_1, telefone_1','ddd_2, telefone_2','ddd_fax, fax','correio_eletronico','situacao_especial','data_situacao_especial'],'matriz e filiais')
g+=tabela('socios',AZUL,['*cnpj_basico','identificador_socio','nome_socio_razao_social','cpf_cnpj_socio','*qualificacao_socio','data_entrada_sociedade','*pais','representante_legal','nome_do_representante','*qualificacao_representante_legal','faixa_etaria'],'quadro societário')
g+=tabela('simples',LARANJA,['*cnpj_basico','opcao_pelo_simples','data_opcao_simples','data_exclusao_simples','opcao_mei','data_opcao_mei','data_exclusao_mei'],'Simples Nacional e MEI')
g+=tabela('ecf_regime',LARANJA,['ano','cnpj','*cnpj_basico','cnpj_da_scp','forma_de_tributacao','quantidade_de_escrituracoes'],'regime tributário (ECF)')
g+=tabela('ecf_imunes_isentas',LARANJA,['cnpj','*cnpj_basico','razao_social','forma_trib','tipo_entidade','cnae, cod_nat','f0000_ano','…'],'ECF')
g+=tabela('ecf_renuncia',LARANJA,['cnpj','*cnpj_basico','razao_social','forma_trib','forma_apur','valores de desoneração','f0000_ano','…'],'IRPJ e CSLL (ECF)')
for n in ['natju','qualsocio','cnae','motivo','municipio','pais']:
    g+=tabela(n,VERDE,['*codigo','descricao'],'domínio')

def um_n(a,pa,b,pb,card):
    return f'{a}:{pa}:e -> {b}:{pb}:w [headlabel="{card}", labeldistance=1.8, labelangle=20];\n'
g+=um_n('empresas','cnpj_basico','estabelecimentos','cnpj_basico','N')
g+=um_n('empresas','cnpj_basico','socios','cnpj_basico','N')
g+=um_n('empresas','cnpj_basico','simples','cnpj_basico','0..1')
g+=um_n('empresas','cnpj_basico','ecf_regime','cnpj_basico','N')
g+=um_n('empresas','cnpj_basico','ecf_imunes_isentas','cnpj_basico','N')
g+=um_n('empresas','cnpj_basico','ecf_renuncia','cnpj_basico','N')
def dom(a,pa,d):
    return f'{a}:{pa}:e -> {d}:codigo:w [color="{VERDE}99", style=dashed];\n'
g+=f'natju:codigo:e -> empresas:natureza_juridica:w [color="{VERDE}99", style=dashed];\n'
g+=tabela('qualsocio_resp',VERDE,['*codigo','descricao'],'domínio').replace('<B>qualsocio_resp</B>','<B>qualsocio</B>')
g+=f'qualsocio_resp:codigo:e -> empresas:qualificacao_responsavel:w [color="{VERDE}99", style=dashed];\n'
g+=dom('estabelecimentos','motivo_situacao_cadastral','motivo')
g+=dom('estabelecimentos','pais','pais')
g+=dom('estabelecimentos','cnae_fiscal_principal','cnae')
g+=dom('estabelecimentos','municipio','municipio')
g+=dom('socios','qualificacao_socio','qualsocio')
g+=dom('socios','pais','pais')
g+=dom('socios','qualificacao_representante_legal','qualsocio')
g+='{rank=same; estabelecimentos; socios; simples; ecf_regime; ecf_imunes_isentas; ecf_renuncia}\n}\n'
open('docs/modelo_dados.dot','w').write(g)

def caixa(n,t,s,cor,forma='box'):
    return f'{n} [shape={forma}, style="rounded,filled", fillcolor="{cor}", color="{cor}", fontcolor=white, margin="0.22,0.14", label=<<B>{t}</B><BR/><FONT POINT-SIZE="10">{s}</FONT>>];\n'
f=f'''digraph fluxo {{
graph [rankdir=LR, nodesep=0.45, ranksep=0.55, dpi=130, bgcolor="white", fontname="{FONT}", labelloc=t, fontsize=18, label="Fluxo de execução\\n "];
node [fontname="{FONT}", fontsize=12];
edge [color="#4A5568", penwidth=1.6, fontname="{FONT}", fontsize=10];
'''
f+=caixa('rf','Receita Federal','CNPJ (37 arquivos zip)',CINZA,'box')
f+=caixa('ecf','Receita Federal','ECF (regime tributário)',CINZA,'box')
f+=caixa('s0','0 · pacotes','verifica bibliotecas',CINZA)
f+=caixa('s2','2 · download','retoma se cair',AZUL)
f+=caixa('s3','3 · unzip','confere tamanhos',AZUL)
f+=caixa('s4','4 · database','carga e índices',AZUL)
f+=caixa('db','cnpj_AAAA-MM.db','SQLite',VERDE,'cylinder').replace('style="rounded,filled"','style="filled"')
f+=caixa('s5','5 · consultas','exporta CSV',AZUL)
f+=caixa('s6','6 · regime tributário','baixa e carrega a ECF',LARANJA)
f+='s0 -> s2 [style=dashed]; rf -> s2; s2 -> s3 -> s4 -> db -> s5; ecf -> s6; s6 -> db [constraint=false];\n{rank=same; db; s6; }\n}\n'
open('docs/fluxo.dot','w').write(f)
for n in ['modelo_dados','fluxo']:
    subprocess.run(['dot','-Tpng',f'docs/{n}.dot','-o',f'docs/{n}.png'],check=True)
