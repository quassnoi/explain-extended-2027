/* Copy-paste for easier field setup
                ARRAY[
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_0_00]
                ]
*/

WITH RECURSIVE
        field (content) AS
        (
        VALUES  (
                -- Dividers (top and left) are represented by the first two digits of the cell like this:
                -- ↑_←_XX
                ARRAY[
                ARRAY[0_0_00, 0_0_03, 0_1_00, 0_0_00, 0_1_00, 0_0_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_1_02, 0_0_00, 0_1_00, 0_0_00, 0_0_00],
                ARRAY[0_0_04, 0_0_00, 0_0_00, 0_0_00, 0_1_07, 0_0_00, 0_1_00, 0_0_00],
                ARRAY[0_0_00, 0_0_01, 0_1_00, 0_0_00, 0_0_00, 0_1_09, 0_0_00, 0_1_00],
                ARRAY[0_0_00, 0_1_00, 0_0_06, 0_1_00, 0_0_00, 0_0_00, 0_0_08, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_1_00, 0_0_05, 0_1_00, 0_0_00, 0_0_00, 0_0_11],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_1_00, 0_0_10, 0_1_00, 0_0_00, 0_0_00],
                ARRAY[0_0_00, 0_0_00, 0_0_00, 0_0_00, 0_1_00, 0_0_00, 0_1_12, 0_0_00]
                ]
                )
        ),
        main AS
        (
        SELECT  *
        FROM    field
        CROSS JOIN LATERAL
                (
                SELECT  ARRAY_LENGTH(content, 1) AS field_height,
                        ARRAY_LENGTH(content, 2) AS field_width
                ) dims
        CROSS JOIN LATERAL
                (
                WITH RECURSIVE
                        loop AS
                        (
                        SELECT  ARRAY[current] AS filled,
                                ARRAY[]::INT[] AS moves,
                                current,
                                2 AS next
                        FROM    field
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(0, field_height - 1) y
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(0, field_width - 2) x
                        CROSS JOIN LATERAL
                                (SELECT y * field_width + x AS current) c
                        WHERE   content[y + 1][x + 1] % 100 = 1
                        UNION ALL
                        SELECT  new_filled, new_moves, new_current, new_next
                        FROM    loop
                        CROSS JOIN LATERAL
                                (
                                SELECT  current % field_width AS x,
                                        current / field_width AS y
                                ) position
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(0, 3) AS direction
                        JOIN LATERAL
                                (
                                SELECT  x + (CASE direction WHEN 1 THEN 1 WHEN 3 THEN -1 ELSE 0 END) AS nx,
                                        y + (CASE direction WHEN 0 THEN -1 WHEN 2 THEN 1 ELSE 0 END) AS ny
                                ) new_position
                        ON      nx >= 0 AND nx < field_width
                                AND ny >= 0 AND ny < field_height
                                AND NOT (nx <> x AND (content[y + 1][GREATEST(x, nx) + 1] % 1000) / 100 = 1)
                                AND NOT (ny <> y AND content[GREATEST(ny, y) + 1][x + 1] / 1000 = 1)
                                AND NOT (content[ny + 1][nx + 1] % 100 > next)
                        JOIN LATERAL
                                (
                                SELECT  ny * field_width + nx AS new_current
                                ) n1
                        ON NOT new_current = ANY(filled)
                        CROSS JOIN LATERAL
                                (
                                SELECT  filled || new_current AS new_filled,
                                        moves || direction AS new_moves,
                                        next + CASE content[ny + 1][nx + 1] % 100 WHEN next THEN 1 ELSE 0 END AS new_next
                                ) n2
                        )
                SELECT  *
                FROM    loop
                ) AS l
        WHERE   CARDINALITY(filled) = CARDINALITY(content)
        )
SELECT  row
FROM    (
        SELECT  y, STRING_AGG(cell, '' ORDER BY x) AS row
        FROM    main
        CROSS JOIN LATERAL
                (
                SELECT  *
                FROM    UNNEST(filled) WITH ORDINALITY f (current, step)
                CROSS JOIN LATERAL
                        (
                        SELECT  current % field_width AS x,
                                current / field_width AS y
                        ) position
                CROSS JOIN LATERAL
                        (
                        SELECT  moves[step - 1] AS pmove,
                                (moves[step] + 2) % 4 move
                        ) m
                CROSS JOIN LATERAL
                        (
                        SELECT  content[y + 1][x + 1] AS current_content
                        ) cc
                CROSS JOIN LATERAL
                        (
                        SELECT  current_content % 100 AS current_checkpoint
                        ) ccp
                CROSS JOIN LATERAL
                        (
                        SELECT  CASE
                                WHEN current_checkpoint > 0 THEN
                                        CHR(current_checkpoint + CASE WHEN current_checkpoint <= 9 THEN 48 ELSE 55 END)
                                ELSE    CASE ARRAY[LEAST(pmove, move), GREATEST(pmove, move)]
                                        WHEN ARRAY[0, 1] THEN '┐'
                                        WHEN ARRAY[0, 2] THEN '│'
                                        WHEN ARRAY[0, 3] THEN '┌'
                                        WHEN ARRAY[1, 2] THEN '┘'
                                        WHEN ARRAY[1, 3] THEN '─'
                                        WHEN ARRAY[2, 3] THEN '└'
                                        ELSE '*'
                                        END
                                END AS cell
                        ) cn
                )
        GROUP BY
                y
        ) rows
ORDER BY
        y
