-- PERGUNTA DE NEGÓCIO 6:
-- Qual o percentual de estudantes de cada curso que participam de grupos de estudo?
-- (cada estudante deve ser contado uma única vez por curso, mesmo que participe de vários grupos)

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


