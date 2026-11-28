/*
=============================================================================
Índices das Consultas de Negócio

Documentação:
Os índices abaixo foram criados a partir das seis perguntas de negócio e da
procedure sp_participacao_grupos (usada pela pergunta 2). Para cada índice
está escrito qual consulta ele atende e por quê.

As chaves primárias (PK) e as restrições UNIQUE já criam índices sozinhas.
Por isso, os índices abaixo são só para colunas que as consultas usam em
filtros (WHERE), junções (JOIN), subconsultas e agrupamentos (GROUP BY) e que
ainda não tinham índice. O SQL Server também não cria índice automático para
chave estrangeira (FK), então várias FKs usadas nas consultas entram aqui.

Todos os índices foram conferidos no plano de execução: cada um aparece sendo
usado por pelo menos uma consulta (ver docs/planos_execucao).

Cada índice é apagado antes de ser criado (DROP INDEX IF EXISTS), assim o
script pode ser executado mais de uma vez sem dar erro.
=============================================================================
*/


-- -----------------------------------------------------------------
-- ÍNDICE 1: publicações por autor e data
-- Consultas atendidas: pergunta 2 e pergunta 4
-- Finalidade: a pergunta 4 verifica, para cada estudante, se existe alguma
-- publicação dele (id_autor) a partir de uma data (data_publicacao) e busca
-- a data da última publicação (MAX). A pergunta 2 procura quem publicou
-- dentro de um mês. Com o índice ordenado por autor e depois por data, o
-- banco vai direto nas publicações daquele estudante, já em ordem de data,
-- sem ler a tabela toda. Também cobre a chave estrangeira id_autor.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_publicacao_autor_data ON publicacao;
CREATE NONCLUSTERED INDEX ix_publicacao_autor_data
	ON publicacao (id_autor, data_publicacao);
GO


-- -----------------------------------------------------------------
-- ÍNDICE 2: publicações por data
-- Consulta atendida: pergunta 5
-- Finalidade: a pergunta 5 pega todas as publicações de um período
-- (data_publicacao entre duas datas) e depois conta por autor (id_autor).
-- Com o índice ordenado por data, o banco lê só as publicações do período.
-- O INCLUDE (id_autor) guarda o autor junto no índice, então o banco não
-- precisa voltar na tabela para buscar essa coluna.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_publicacao_data ON publicacao;
CREATE NONCLUSTERED INDEX ix_publicacao_data
	ON publicacao (data_publicacao)
	INCLUDE (id_autor);
GO


-- -----------------------------------------------------------------
-- ÍNDICE 3: comentários por usuário e data
-- Consultas atendidas: pergunta 2 e pergunta 4
-- Finalidade: mesma ideia do índice 1, só que para comentários. As consultas
-- verificam se existe algum comentário do estudante (id_usuario) em um
-- período (data_comentario), e a pergunta 4 busca a data do último
-- comentário (MAX). Também cobre a chave estrangeira id_usuario.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_comentario_usuario_data ON comentario;
CREATE NONCLUSTERED INDEX ix_comentario_usuario_data
	ON comentario (id_usuario, data_comentario);
GO


-- -----------------------------------------------------------------
-- ÍNDICE 4: comentários por publicação
-- Consulta atendida: pergunta 1
-- Finalidade: a pergunta 1 conta quantos comentários cada publicação recebeu
-- (GROUP BY id_publicacao). A chave primária da tabela comentario é o
-- id_comentario, então sem este índice o banco precisa ler todos os
-- comentários. Também cobre a chave estrangeira id_publicacao.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_comentario_publicacao ON comentario;
CREATE NONCLUSTERED INDEX ix_comentario_publicacao
	ON comentario (id_publicacao);
GO


-- -----------------------------------------------------------------
-- ÍNDICE 5: curtidas por publicação
-- Consulta atendida: pergunta 1
-- Finalidade: a pergunta 1 conta quantas curtidas cada publicação recebeu
-- (GROUP BY id_publicacao). A chave primária da tabela curtida é
-- (id_usuario, id_publicacao), que começa pelo usuário e por isso não ajuda
-- a achar as curtidas de uma publicação. Este índice começa pela publicação.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_curtida_publicacao ON curtida;
CREATE NONCLUSTERED INDEX ix_curtida_publicacao
	ON curtida (id_publicacao);
GO


-- -----------------------------------------------------------------
-- ÍNDICE 6: participação nos grupos por usuário
-- Consultas atendidas: pergunta 6 e pergunta 3
-- Finalidade: a pergunta 6 verifica se cada estudante participa de algum
-- grupo (EXISTS com id_usuario) e a pergunta 3 confere se o remetente e o
-- destinatário das mensagens são participantes do grupo. A chave primária
-- da tabela é (id_grupo, id_usuario), que começa pelo grupo. Para procurar
-- pelo usuário, é preciso um índice que comece por id_usuario.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_participante_grupo_usuario ON participante_grupo;
CREATE NONCLUSTERED INDEX ix_participante_grupo_usuario
	ON participante_grupo (id_usuario);
GO


-- -----------------------------------------------------------------
-- ÍNDICE 7: mensagens por remetente e destinatário
-- Consulta atendida: pergunta 3
-- Finalidade: a pergunta 3 só considera as mensagens em que o remetente
-- (id_remetente) e o destinatário (id_destinatario) são participantes do
-- mesmo grupo. O índice guarda as duas colunas juntas e ocupa menos espaço
-- que a tabela inteira (que tem o texto das mensagens), então o banco lê
-- menos dados para fazer essa verificação. Também cobre as duas chaves
-- estrangeiras.
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_mensagem_remetente_destinatario ON mensagem;
CREATE NONCLUSTERED INDEX ix_mensagem_remetente_destinatario
	ON mensagem (id_remetente, id_destinatario);
GO


-- -----------------------------------------------------------------
-- Remove índices de testes anteriores que não são usados por nenhuma
-- consulta (só para quem executou uma versão anterior deste script)
-- -----------------------------------------------------------------
DROP INDEX IF EXISTS ix_comentario_data ON comentario;
DROP INDEX IF EXISTS ix_participante_grupo_data_entrada ON participante_grupo;
GO


-- =============================================================================
-- CONFERÊNCIA: lista os índices criados por este script
-- =============================================================================
SELECT
	t.name AS tabela,
	i.name AS indice,
	i.type_desc AS tipo
FROM sys.indexes i
INNER JOIN sys.tables t ON t.object_id = i.object_id
WHERE i.name LIKE 'ix[_]%'
ORDER BY t.name, i.name;
GO
