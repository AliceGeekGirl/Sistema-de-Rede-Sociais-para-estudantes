-- PERGUNTA DE NEGÓCIO 6:
-- Qual o percentual de estudantes de cada curso que participam de grupos de estudo?
-- (cada estudante deve ser contado uma única vez por curso, mesmo que participe de vários grupos)

-- Como a consulta funciona
-- Uma consulta que junta usuario com participante_grupo repete o estudante uma vez
-- para cada grupo em que ele está. Contar essas linhas infla o resultado (veja a
-- DEMONSTRAÇÃO 1, que passa de 100%). Para evitar isso, a CTE abaixo marca cada
-- estudante com 1 (participa de pelo menos um grupo) ou 0 (não participa), usando
-- EXISTS. O EXISTS só pergunta "existe alguma participação?", então o estudante
-- continua com uma única linha, não importa em quantos grupos esteja.
-- Depois disso, o percentual é a soma dos 1 dividida pelo total de estudantes do curso.
--
-- Os cursos são agrupados por id_curso (e não só pelo nome) porque o mesmo nome de
-- curso existe em instituições diferentes (ex.: Engenharia de Computação na UniSATC
-- e na Unicamp). Por isso a sigla da instituição também aparece no resultado.
-- Cursos sem nenhum estudante cadastrado não aparecem, pois o percentual deles
-- não existe (seria uma divisão por zero).

-- -----------------------------------------------------------------
-- CTE: uma linha por estudante, indicando se participa de algum grupo
-- -----------------------------------------------------------------
WITH estudantes AS (
	SELECT
		u.id_usuario,
		u.id_curso,
		CASE WHEN EXISTS (SELECT 1
		                  FROM participante_grupo pg
		                  WHERE pg.id_usuario = u.id_usuario)
		     THEN 1 ELSE 0 END AS participa_de_grupo
	FROM usuario u
)

-- -----------------------------------------------------------------
-- Consulta final: total, participantes e percentual por curso
-- -----------------------------------------------------------------
SELECT
	c.id_curso,
	c.nome AS curso,
	i.sigla AS instituicao,
	COUNT(*) AS total_estudantes,
	SUM(e.participa_de_grupo) AS estudantes_em_grupos,
	CAST(100.0 * SUM(e.participa_de_grupo) / COUNT(*) AS DECIMAL(5,2)) AS percentual_em_grupos
FROM estudantes e
INNER JOIN curso c ON c.id_curso = e.id_curso
INNER JOIN instituicao i ON i.id_instituicao = c.id_instituicao
GROUP BY c.id_curso, c.nome, i.sigla
ORDER BY percentual_em_grupos DESC, c.nome;
GO


-- Consulta complementar: percentual geral da plataforma (todos os cursos juntos)
SELECT
	COUNT(*) AS total_estudantes,
	SUM(CASE WHEN EXISTS (SELECT 1 FROM participante_grupo pg WHERE pg.id_usuario = u.id_usuario)
	         THEN 1 ELSE 0 END) AS estudantes_em_grupos,
	CAST(100.0 * SUM(CASE WHEN EXISTS (SELECT 1 FROM participante_grupo pg WHERE pg.id_usuario = u.id_usuario)
	                      THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS percentual_geral
FROM usuario u;
GO


/*
=============================================================================
RESPOSTA E ANÁLISE DA PERGUNTA 6

Resposta (com os dados de teste de popula_tabelas.sql):

	Curso                                         Instituição  Total  Em grupos  Percentual
	Engenharia de Software                        UniSATC        5        5       100,00%
	Medicina                                      Unicamp        4        4       100,00%
	Engenharia de Computação                      UniSATC        5        4        80,00%
	Psicologia                                    UniSATC        5        3        60,00%
	Direito                                       UNESC          4        2        50,00%
	Ciência de Dados e Inteligência Artificial    UniSENAI       4        0         0,00%

	Geral: 18 dos 27 estudantes participam de grupos (66,67%).

Recursos utilizados:
	- WITH (CTE): separa a consulta em duas etapas. A primeira marca cada
	  estudante (participa ou não) e a segunda calcula o percentual por curso.
	- EXISTS em subconsulta correlacionada: verifica se o estudante tem pelo
	  menos uma participação, sem multiplicar linhas. É isso que garante que
	  ninguém seja contado mais de uma vez no curso.
	- CASE WHEN: transforma o resultado do EXISTS em 1 ou 0, para poder somar.
	- SUM e COUNT: SUM(participa_de_grupo) conta os estudantes em grupos e
	  COUNT(*) conta todos os estudantes do curso (uma linha por estudante).
	- 100.0 * ... / COUNT(*): o 100.0 (com decimal) evita a divisão inteira,
	  que daria 0 para qualquer percentual abaixo de 100.
	- CAST(... AS DECIMAL(5,2)): mostra o percentual com duas casas decimais.

Análise:
	- Engenharia de Software e Medicina têm 100% de adesão: todos os estudantes
	  desses cursos estão em pelo menos um grupo.
	- Ciência de Dados e IA tem 0%: nenhum estudante do curso participa de
	  grupo. É o mesmo curso que apareceu sem publicações na pergunta 5 e entre
	  os inativos na pergunta 4, então é o curso que ainda não engajou na rede
	  e pode ser alvo de uma ação de incentivo (convite para grupos, por exemplo).
	- Direito (50%) e Psicologia (60%) ficam abaixo da média geral de 66,67%.
	- Dos 91 cursos cadastrados, só 6 têm estudantes nos dados de teste.
	  Os outros 85 não aparecem porque não têm base para calcular o percentual.
=============================================================================
*/


-- =============================================================================
-- DEMONSTRAÇÃO 1: o erro de contar o mesmo estudante várias vezes
-- Aqui está a forma ERRADA, só para comparar: juntar usuario com
-- participante_grupo e usar COUNT(*). Como o estudante aparece uma vez por
-- grupo, o "percentual" passa de 100%.
-- Resultado esperado: Engenharia de Software com 500,00% (25 linhas para
-- 5 estudantes), Engenharia de Computação com 400,00%, Medicina com 375,00%,
-- Psicologia com 366,67% e Direito com 350,00%.
-- =============================================================================
SELECT
	c.nome AS curso,
	COUNT(*) AS linhas_contadas,
	COUNT(DISTINCT u.id_usuario) AS estudantes_reais,
	CAST(100.0 * COUNT(*) / COUNT(DISTINCT u.id_usuario) AS DECIMAL(6,2)) AS percentual_errado
FROM usuario u
INNER JOIN curso c ON c.id_curso = u.id_curso
INNER JOIN participante_grupo pg ON pg.id_usuario = u.id_usuario
GROUP BY c.id_curso, c.nome
ORDER BY percentual_errado DESC;
GO


-- =============================================================================
-- DEMONSTRAÇÃO 2: um estudante entra em dois grupos e é contado uma vez só
-- Dentro de uma transação, a Tatiane Ribeiro (id 24, Ciência de Dados e IA,
-- que não estava em nenhum grupo) entra nos grupos 1 e 2.
-- Resultado esperado: o curso passa de 0,00% para 25,00% (1 de 4 estudantes),
-- e não 50%, mesmo com duas participações. O percentual geral vai para 70,37%
-- (19 de 27).
-- No final, o ROLLBACK desfaz as entradas, então os dados não mudam.
-- =============================================================================
BEGIN TRANSACTION;

INSERT INTO participante_grupo (id_grupo, id_usuario)
VALUES (1, 24),
       (2, 24);

WITH estudantes AS (
	SELECT u.id_usuario, u.id_curso,
	       CASE WHEN EXISTS (SELECT 1 FROM participante_grupo pg WHERE pg.id_usuario = u.id_usuario)
	            THEN 1 ELSE 0 END AS participa_de_grupo
	FROM usuario u
)
SELECT
	c.nome AS curso,
	i.sigla AS instituicao,
	COUNT(*) AS total_estudantes,
	SUM(e.participa_de_grupo) AS estudantes_em_grupos,
	CAST(100.0 * SUM(e.participa_de_grupo) / COUNT(*) AS DECIMAL(5,2)) AS percentual_em_grupos
FROM estudantes e
INNER JOIN curso c ON c.id_curso = e.id_curso
INNER JOIN instituicao i ON i.id_instituicao = c.id_instituicao
WHERE c.id_curso = (SELECT id_curso FROM usuario WHERE id_usuario = 24)
GROUP BY c.id_curso, c.nome, i.sigla;

-- Percentual geral depois das entradas
SELECT CAST(100.0 * SUM(CASE WHEN EXISTS (SELECT 1 FROM participante_grupo pg WHERE pg.id_usuario = u.id_usuario)
                             THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS percentual_geral
FROM usuario u;

-- Desfaz as entradas de teste
ROLLBACK TRANSACTION;
GO
