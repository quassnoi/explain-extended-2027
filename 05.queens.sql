/* Copy-paste for easier field setup
                ARRAY[
                ARRAY[00, 00, 00, 00, 00, 00],
                ARRAY[00, 00, 00, 00, 00, 00],
                ARRAY[00, 00, 00, 00, 00, 00],
                ARRAY[00, 00, 00, 00, 00, 00],
                ARRAY[00, 00, 00, 00, 00, 00],
                ARRAY[00, 00, 00, 00, 00, 00]
                ]
*/

WITH RECURSIVE
        field (content) AS
        (
        VALUES  (
                ARRAY[
                ARRAY[01, 01, 01, 01, 01, 01, 01, 01],
                ARRAY[01, 01, 02, 02, 02, 02, 01, 01],
                ARRAY[03, 02, 02, 04, 04, 02, 02, 01],
                ARRAY[03, 02, 04, 04, 04, 04, 05, 01],
                ARRAY[03, 02, 04, 04, 04, 04, 05, 01],
                ARRAY[03, 02, 02, 04, 04, 06, 05, 01],
                ARRAY[03, 03, 02, 07, 06, 06, 01, 01],
                ARRAY[03, 03, 03, 07, 07, 08, 08, 08]
                ]
                )
        ),
        main AS
        (
        SELECT  dims.*, l.*
        FROM    field
        CROSS JOIN LATERAL
                (
                SELECT  ARRAY_LENGTH(content, 1) AS size
                ) dims
        CROSS JOIN LATERAL
                (
                SELECT  ARRAY_AGG(color ORDER BY count) AS colors
                FROM    (
                        SELECT  color, COUNT(*) AS count
                        FROM    UNNEST(content) color
                        GROUP BY
                                color
                        ) c
                ) c
        CROSS JOIN LATERAL
                (
                WITH RECURSIVE
                        loop AS
                        (
                        SELECT  content, 0 AS queens, 0 AS nx, 0 AS ny
                        FROM    field
                        UNION ALL
                        SELECT  new_content, new_queens, x, y
                        FROM    loop
                        CROSS JOIN LATERAL
                                (
                                SELECT  x, y, current
                                FROM    GENERATE_SERIES(1, size) AS y
                                CROSS JOIN LATERAL
                                        GENERATE_SERIES(1, size) AS x
                                CROSS JOIN LATERAL (SELECT content[y][x] AS current)
                                WHERE   current / 100 = 0
                                        AND current % 100 = colors[queens + 1]
                                ) c
                        CROSS JOIN LATERAL
                                (
                                SELECT  ARRAY_AGG(row) AS new_content,
                                        SUM(new_queens)::INT AS new_queens
                                FROM    GENERATE_SERIES(1, size) AS ny
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  ARRAY_AGG(new_compared) AS row,
                                                SUM(CASE new_compared / 100 WHEN 2 THEN 1 ELSE 0 END)::INT AS new_queens
                                        FROM    GENERATE_SERIES(1, size) AS nx
                                        CROSS JOIN LATERAL (SELECT content[ny][nx] AS compared)
                                        CROSS JOIN LATERAL
                                                (
                                                SELECT  CASE
                                                        WHEN    (nx, ny) = (x, y) THEN
                                                                200 + current
                                                        WHEN    ny = y
                                                                OR nx = x
                                                                OR (nx BETWEEN x - 1 AND x + 1 AND ny BETWEEN y - 1 AND y + 1)
                                                                OR (compared % 100) = current THEN
                                                                100 + (compared % 100)
                                                        ELSE    compared
                                                        END AS new_compared
                                                ) AS n
                                        )
                                ) AS n
                        )
                SELECT  *
                FROM    loop
                ) l
        ),
        solution AS
        (
        SELECT  *
        FROM    main
        WHERE   queens = size
        )
SELECT  chart
FROM    solution
CROSS JOIN LATERAL
        (
        SELECT  STRING_AGG(row, E'\n') AS chart
        FROM    GENERATE_SERIES(1, size) y
        CROSS JOIN LATERAL
                (
                SELECT  STRING_AGG(symbol, '') AS row
                FROM    UNNEST(content[(y):(y)][:]) AS cell
                CROSS JOIN LATERAL
                        (SELECT cell / 100 = 2 AS queen, cell % 100 AS color) c
                CROSS JOIN LATERAL
                        (SELECT CHR(color + CASE WHEN queen THEN 127247 ELSE 64 END) AS symbol) s
                ) rows
        ) charts
