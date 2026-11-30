Quais grupos de estudo possuem maior volume de mensagens trocadas entre seus participantes?

SELECT TOP 10
    g.id_grupo,
    g.nome AS grupo,
    COUNT(m.id_mensagem) AS total_mensagens
FROM grupo_estudo g
JOIN participante_grupo pg
    ON pg.id_grupo = g.id_grupo
JOIN mensagem m
    ON m.id_remetente = pg.id_usuario
    OR m.id_destinatario = pg.id_usuario
GROUP BY
    g.id_grupo,
    g.nome
ORDER BY
    total_mensagens DESC;
