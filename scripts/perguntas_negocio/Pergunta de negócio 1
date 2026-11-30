-- Quais são as 10 publicações com maior engajamento na plataforma UniConnect, considerando a quantidade de curtidas e comentários recebidos?


SELECT TOP 10
    p.id_publicacao,
    u.nome AS autor,
    LEFT(p.conteudo, 60) AS trecho,
    COALESCE(c.total_curtidas, 0) AS curtidas,
    COALESCE(m.total_comentarios, 0) AS comentarios,
    COALESCE(c.total_curtidas, 0) +
    COALESCE(m.total_comentarios, 0) AS engajamento

FROM publicacao p

JOIN usuario u
    ON u.id_usuario = p.id_autor

LEFT JOIN (
    SELECT
        id_publicacao,
        COUNT(*) AS total_curtidas
    FROM curtida
    GROUP BY id_publicacao
) c
    ON c.id_publicacao = p.id_publicacao

LEFT JOIN (
    SELECT
        id_publicacao,
        COUNT(*) AS total_comentarios
    FROM comentario
    GROUP BY id_publicacao
) m
    ON m.id_publicacao = p.id_publicacao

ORDER BY
    engajamento DESC,
    curtidas DESC,
    p.data_publicacao DESC;
