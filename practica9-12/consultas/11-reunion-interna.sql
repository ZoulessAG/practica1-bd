-- Reuniones: interna, externa, autorreunión y multitabla (1/4)
-- Pregunta: ¿Cuál es el detalle técnico (tipo de frasco y volumen mínimo) de cada estudio urológico uniendo internamente estudio y prueba_orina?
SELECT e.id_estudio,
       e.nombre_estudio,
       po.tipo_frasco,
       po.volumen_minimo
FROM estudio e
INNER JOIN prueba_orina po ON e.id_estudio = po.id_estudio
ORDER BY e.id_estudio ASC;
