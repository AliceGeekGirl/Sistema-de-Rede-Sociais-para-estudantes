# Análise dos Planos de Execução

Este documento registra os planos de execução das seis perguntas de negócio e da procedure `sp_participacao_grupos`, antes e depois da criação dos índices do arquivo `scripts/ddl/indices/indices.sql`.

## Como os planos foram obtidos

1. Os índices do `indices.sql` foram apagados e cada consulta foi executada com o **plano de execução real** ligado (no SSMS: menu **Consulta → Incluir Plano de Execução Real**, ou `Ctrl + M`) e com `SET STATISTICS IO ON`, que mostra quantas páginas o banco leu de cada tabela (**leituras lógicas**).
2. Depois, o `indices.sql` foi executado e as mesmas consultas foram rodadas de novo.
3. Os planos foram salvos como arquivos `.sqlplan`:
   - `antes/`: planos sem os índices novos
   - `depois/`: planos com os índices novos

Para ver um plano, basta abrir o arquivo `.sqlplan` no SSMS (**Arquivo → Abrir → Arquivo**), que ele aparece em forma gráfica.

Os dados usados são os do `popula_tabelas.sql`. As perguntas 1 e 3 foram registradas nas issues #12 e #14 (o SQL está como imagem nos comentários das issues), e foi esse SQL que foi analisado.

## Operadores que aparecem nos planos

| Operador | O que significa |
|---|---|
| **Clustered Index Scan** | Lê a tabela inteira, linha por linha (o índice clusterizado é a própria tabela). |
| **Clustered Index Seek** | Vai direto nas linhas procuradas usando a chave primária. |
| **Index Seek** | Vai direto nas linhas procuradas usando um índice não clusterizado. |
| **Index Scan** | Lê um índice inteiro. É mais leve que ler a tabela quando o índice tem só as colunas que a consulta precisa. |
| **Nested Loops** | Junção: para cada linha de um lado, procura as linhas do outro lado. |
| **Left Semi Join / Left Anti Semi Join** | Junção que só verifica se existe (`EXISTS`) ou se não existe (`NOT EXISTS`) correspondência. |
| **Merge Join** | Junção de duas listas que já estão ordenadas. |
| **Stream Aggregate** | Faz as contas de agrupamento (`COUNT`, `SUM`, `MAX`). |
| **Sort / TopN Sort** | Ordena os dados (`ORDER BY`). O TopN Sort ordena guardando só as primeiras linhas (`TOP`). |
| **Segment / Sequence Project** | Operadores das funções de janela (`ROW_NUMBER() OVER (PARTITION BY ...)`). |
| **Table Spool** | Guarda um resultado temporário para reaproveitar (aparece com `SUM() OVER`). |

## Resultado por consulta

As leituras lógicas são o total de páginas lidas nas tabelas da consulta. Quanto menor, menos trabalho o banco teve.

### Pergunta 1 – Publicações com maior engajamento

| Tabela | Antes | Depois | Índice e chave usados depois |
|---|---|---|---|
| curtida | Clustered Index Scan | **Index Seek** | `ix_curtida_publicacao` (id_publicacao) |
| comentario | Clustered Index Scan | **Index Seek** | `ix_comentario_publicacao` (id_publicacao) |
| publicacao | Clustered Index Scan | Clustered Index Scan | `pk_publicacao` |
| usuario | Clustered Index Seek | Clustered Index Seek | `pk_usuario` (id_usuario) |

**Leituras lógicas:** 269 → 231

A consulta conta curtidas e comentários por publicação. Antes, o banco lia as tabelas `curtida` e `comentario` inteiras. Com os índices por `id_publicacao`, ele vai direto nas curtidas e comentários de cada publicação. A tabela `publicacao` continua sendo lida inteira porque a consulta precisa calcular o engajamento de todas as publicações para depois escolher as 10 maiores (TopN Sort).

### Pergunta 2 – Grupos com mais estudantes ativos

| Tabela | Antes | Depois | Índice e chave usados depois |
|---|---|---|---|
| publicacao | Clustered Index Scan | **Index Seek** | `ix_publicacao_autor_data` (id_autor, data_publicacao) |
| comentario | Clustered Index Scan | **Index Seek** | `ix_comentario_usuario_data` (id_usuario, data_comentario) |
| @participantes | Table Scan | Table Scan | (variável de tabela, não tem índice) |

**Leituras lógicas:** 621 → 546

A pergunta 2 guarda o resultado da procedure numa variável de tabela e depois verifica quem publicou ou comentou em outubro. Essa verificação passou a usar os índices por usuário e data: em vez de ler todas as publicações e comentários, o banco procura só os de cada estudante dentro do mês. A leitura de `publicacao` caiu de 177 para 118 páginas e a de `comentario` de 48 para 32.

### Pergunta 3 – Grupos com mais discussão

| Tabela | Antes | Depois | Índice e chave usados depois |
|---|---|---|---|
| mensagem | Clustered Index Scan | **Index Scan** | `ix_mensagem_remetente_destinatario` |
| participante_grupo (destinatário) | Clustered Index Scan | **Index Seek** | `ix_participante_grupo_usuario` (id_usuario) |
| participante_grupo (remetente) | Clustered Index Scan | Clustered Index Scan + Merge Join | `pk_participante_grupo` |
| grupo_estudo | Clustered Index Seek | Clustered Index Seek | `pk_grupo_estudo` (id_grupo) |

**Leituras lógicas:** 98 → 96

A consulta compara todas as mensagens com os participantes de cada grupo, então a tabela `mensagem` precisa ser lida toda. A diferença é que agora ela é lida pelo índice, que só tem as colunas `id_remetente` e `id_destinatario`, e não pela tabela, que tem também o texto das mensagens. A verificação do destinatário passou a ser um Index Seek pelo usuário. O ganho em leituras é pequeno porque a tabela de mensagens dos dados de teste é pequena.

### Pergunta 4 – Estudantes sem participação recente

| Tabela | Antes | Depois | Índice e chave usados depois |
|---|---|---|---|
| publicacao (NOT EXISTS) | Clustered Index Scan | **Index Seek** | `ix_publicacao_autor_data` (id_autor, data_publicacao) |
| comentario (NOT EXISTS) | Clustered Index Scan | **Index Seek** | `ix_comentario_usuario_data` (id_usuario, data_comentario) |
| publicacao (MAX) | Clustered Index Scan | **Index Seek** | `ix_publicacao_autor_data` (id_autor) |
| comentario (MAX) | Clustered Index Scan | **Index Seek** | `ix_comentario_usuario_data` (id_usuario) |
| usuario | Clustered Index Scan | Clustered Index Scan | `pk_usuario` |

**Leituras lógicas:** 186 → 130 (a maior redução, cerca de 30%)

Foi a consulta que mais aproveitou os índices. Os dois `NOT EXISTS` aparecem como **Left Anti Semi Join**: para cada estudante, o banco verifica se não existe publicação nem comentário no período. Antes, cada verificação lia as tabelas inteiras. Agora o banco usa as duas colunas da chave do índice (o estudante e a data) e encontra a resposta direto. As subconsultas de `MAX` (última publicação e último comentário) também usam os mesmos índices, já ordenados por data. A tabela `usuario` continua sendo lida inteira porque a pergunta precisa analisar todos os estudantes.

### Pergunta 5 – Estudantes que mais publicam por curso

| Tabela | Antes | Depois | Índice e chave usados depois |
|---|---|---|---|
| publicacao | Clustered Index Scan | **Index Seek** | `ix_publicacao_data` (data_publicacao) |
| usuario | Clustered Index Seek | Clustered Index Seek | `pk_usuario` (id_usuario) |
| curso | Clustered Index Seek | Clustered Index Seek | `pk_curso` (id_curso) |

**Leituras lógicas:** 155 → 154

A consulta filtra as publicações por período, e agora o banco usa o índice por data para ler só as publicações entre as duas datas. Como o período usado (setembro a novembro) pega praticamente todas as publicações dos dados de teste, a diferença em leituras é pequena. Com um período menor, ou com mais publicações, a diferença aumenta. No plano também aparecem os operadores da função de janela (**Segment**, **Sequence Project** e **Table Spool**), que fazem o `ROW_NUMBER()` e o `SUM() OVER` por curso.

### Pergunta 6 – Participação em grupos por curso

| Tabela | Antes | Depois | Índice e chave usados depois |
|---|---|---|---|
| participante_grupo | Clustered Index Scan | **Index Seek** | `ix_participante_grupo_usuario` (id_usuario) |
| usuario | Clustered Index Scan | Clustered Index Scan | `pk_usuario` |
| curso / instituicao | Clustered Index Seek | Clustered Index Seek | chaves primárias |

**Leituras lógicas:** 81 → 80

O `EXISTS` aparece como **Left Semi Join**. Antes, para saber se um estudante participa de algum grupo, o banco precisava ler a tabela `participante_grupo`, porque a chave primária dela começa por `id_grupo` e não pelo usuário. Com o índice por `id_usuario`, ele vai direto nas participações de cada estudante. A tabela `usuario` é lida inteira porque a pergunta analisa todos os estudantes.

### Procedure sp_participacao_grupos

| Tabela | Antes | Depois | Índice e chave usados |
|---|---|---|---|
| participante_grupo | Clustered Index Seek | Clustered Index Seek | `pk_participante_grupo` (id_grupo) |
| grupo_estudo | Clustered Index Scan | Clustered Index Scan | `pk_grupo_estudo` |
| usuario / curso | Clustered Index Seek | Clustered Index Seek | chaves primárias |

**Leituras lógicas:** 396 → 396 (sem mudança)

A procedure não precisou de índice novo. O banco começa pelos grupos e, para cada grupo, busca os participantes pela chave primária `(id_grupo, id_usuario)`, que já começa pelo grupo. O filtro de data é aplicado nessas linhas. Um índice por `data_entrada` chegou a ser testado, mas não foi usado no plano, por isso não entrou no `indices.sql`.

## Conclusões

- **Os índices trocaram leituras da tabela inteira (Scan) por buscas diretas (Seek)** em todas as consultas que filtram por colunas que não eram chave primária: publicações e comentários por estudante e data (perguntas 2 e 4), curtidas e comentários por publicação (pergunta 1), participações por estudante (perguntas 3 e 6) e publicações por data (pergunta 5).
- **As leituras lógicas diminuíram** principalmente na pergunta 4 (186 → 130), na pergunta 2 (621 → 546) e na pergunta 1 (269 → 231).
- **Os ganhos são pequenos porque o volume de dados de teste é pequeno** (por exemplo, 38 publicações). Com poucas linhas, ler a tabela inteira já é rápido. Em uma rede social de verdade, com milhares de publicações, a diferença entre Scan e Seek fica muito maior, porque o Scan cresce junto com a tabela e o Seek continua lendo só o necessário.
- **Algumas tabelas continuam com Scan de propósito**: quando a pergunta precisa de todos os registros (todas as publicações na pergunta 1, todos os estudantes nas perguntas 4 e 6), não existe filtro para o índice usar, e ler tudo é o caminho certo.
- **Só ficaram os índices que aparecem nos planos.** Dois índices testados (`ix_comentario_data` e `ix_participante_grupo_data_entrada`) não foram usados por nenhuma consulta e foram retirados, porque índice sem uso só deixa os `INSERT`, `UPDATE` e `DELETE` mais lentos.
