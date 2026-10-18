/* Copy-paste for easier field setup
                ARRAY[
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0]
                ]
*/

WITH RECURSIVE
        field (content) AS
        (
        VALUES  (
                -- Constraints (top and left) are represented by the first two digits of the cell like this:
                -- ↑_←_X
                -- 1 =
                -- 2 ×
                -- 1 ☀️
                -- 2 🌙
                ARRAY[
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_1_0, 2_0_0, 0_0_0, 0_0_0, 0_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_2],
                ARRAY[1_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_1],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_1, 0_0_2, 0_0_2],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_1, 0_0_0, 0_0_0]
                ]
                )
        ),
        main AS
        (
        SELECT  *
        FROM    (
                SELECT  ARRAY_LENGTH(content, 1) AS field_height,
                        ARRAY_LENGTH(content, 2) AS field_width,
                        CARDINALITY(content) AS total
                FROM    field
                ) dims
        CROSS JOIN LATERAL
                (
                WITH RECURSIVE
                        loop AS
                        (
                        SELECT  content,
                                (
                                SELECT  SUM(CASE WHEN cell % 10 > 0 THEN 1 ELSE 0 END)
                                FROM    UNNEST(content) cell
                                ) AS filled
                        FROM    field
                        UNION ALL
                        SELECT  new_content, filled + 1
                        FROM    loop
                        CROSS JOIN LATERAL
                                (
                                SELECT  x, y, current_cell
                                FROM    GENERATE_SERIES(1, field_height) y
                                CROSS JOIN LATERAL
                                        GENERATE_SERIES(1, field_width) x
                                CROSS JOIN LATERAL (SELECT content[y][x] AS current_cell) c
                                WHERE   current_cell % 10 = 0
                                LIMIT 1
                                ) c
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(1, 2) candidate
                        JOIN LATERAL
                                (
                                SELECT  COUNT(*) AS verticals
                                FROM    UNNEST(content[:][(x):(x)]) WITH ORDINALITY q (cell, yc)
                                WHERE   CASE yc WHEN y THEN candidate ELSE cell END % 10 = candidate
                                )
                        ON      verticals <= field_height / 2
                        JOIN LATERAL
                                (
                                SELECT  COUNT(*) AS horizontals
                                FROM    UNNEST(content[(y):(y)][:]) WITH ORDINALITY q (cell, xc)
                                WHERE   CASE xc WHEN x THEN candidate ELSE cell END % 10 = candidate
                                )
                        ON      horizontals <= field_width / 2
                        JOIN LATERAL
                                (
                                SELECT  COUNT(*) AS extras
                                FROM    GENERATE_SERIES(-1, 1) shift
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  content[(y):(y)][(x + shift - 1):(x + shift + 1)]
                                        UNION ALL
                                        SELECT  content[(y + shift - 1):(y + shift + 1)][(x):(x)]
                                        ) slices (slice)
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  COUNT(*) + 1 AS slice_count
                                        FROM    UNNEST(slice) AS s (cell)
                                        WHERE   cell % 10 = candidate
                                        )
                                WHERE   slice_count > 2
                                )
                        ON      extras = 0
                        JOIN LATERAL
                                (
                                SELECT  COUNT(*) AS constraint_violations
                                FROM    (
                                        VALUES
                                        (x - 1, y),
                                        (x, y - 1),
                                        (x + 1, y),
                                        (x, y + 1)
                                        ) AS nc (nx, ny)
                                CROSS JOIN LATERAL (SELECT NULLIF(content[ny][nx] % 10, 0)) o (other)
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  CASE WHEN nx < x OR ny < y THEN current_cell ELSE content[ny][nx] END AS constraint_holder
                                        ) ch
                                WHERE   CASE
                                        CASE
                                        WHEN nx <> x THEN
                                                (constraint_holder % 100) / 10
                                        WHEN ny <> y THEN
                                                constraint_holder / 100
                                        END
                                        WHEN 1 THEN
                                                candidate <> other
                                        WHEN 2 THEN
                                                candidate = other
                                        END
                                )
                        ON      constraint_violations = 0
                        CROSS JOIN LATERAL
                                (
                                SELECT  ARRAY_AGG(row) AS new_content
                                FROM    GENERATE_SERIES(1, field_height) ny
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  ARRAY_AGG(CASE (nx, ny) WHEN (x, y) THEN (cell / 10 * 10) + candidate ELSE cell END) AS row
                                        FROM    GENERATE_SERIES(1, field_width) nx
                                        CROSS JOIN LATERAL (SELECT content[ny][nx] AS cell) c
                                        ) rows
                                ) nl
                        )
                SELECT  *
                FROM    loop
                ) l
        WHERE   filled = total
        )
SELECT  solution
FROM    main
CROSS JOIN LATERAL
        (
        SELECT  STRING_AGG(row, E'\n') AS solution
        FROM    GENERATE_SERIES(1, field_height) AS y
        CROSS JOIN LATERAL
                (
                SELECT  STRING_AGG(CASE content[y][x] % 10 WHEN 1 THEN '☀️' WHEN 2 THEN '🌙' ELSE '*' END, '') row
                FROM    GENERATE_SERIES(1, field_width) AS x
                ) rows
        ) solutions


