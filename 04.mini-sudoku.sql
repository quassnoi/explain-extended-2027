/* Copy-paste for easier field setup
                ARRAY[
                ARRAY[0, 0, 0, 0, 0, 0],
                ARRAY[0, 0, 0, 0, 0, 0],
                ARRAY[0, 0, 0, 0, 0, 0],
                ARRAY[0, 0, 0, 0, 0, 0],
                ARRAY[0, 0, 0, 0, 0, 0],
                ARRAY[0, 0, 0, 0, 0, 0]
                ]
*/

WITH    RECURSIVE
        field (content) AS
        (
        VALUES  (
                ARRAY[
                ARRAY[1, 2, 0, 0, 0, 0],
                ARRAY[3, 4, 0, 0, 0, 1],
                ARRAY[0, 0, 0, 0, 0, 2],
                ARRAY[4, 0, 0, 0, 0, 0],
                ARRAY[5, 0, 0, 0, 4, 3],
                ARRAY[0, 0, 0, 0, 1, 5]
                ]
                )
        ),
        loop AS
        (
        SELECT  content, test
        FROM    field
        CROSS JOIN LATERAL
                GENERATE_SERIES(1, 6) AS test
        UNION ALL
        SELECT  next.content, next_test
        FROM    loop
        CROSS JOIN LATERAL
                (
                SELECT  *
                FROM    (
                        SELECT  cx, cy
                        FROM    GENERATE_SERIES(1, 6) AS cy
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(1, 6) AS cx
                        WHERE   content[cy][cx] = 0
                        LIMIT   1
                        ) cell
                LEFT JOIN LATERAL
                        (
                        SELECT  TRUE
                        FROM    GENERATE_SERIES(1, 6) AS x
                        WHERE   x <> cx
                                AND content[cy][x] = test
                        LIMIT   1
                        ) ht (h)
                ON      h
                LEFT JOIN LATERAL
                        (
                        SELECT  TRUE
                        FROM    GENERATE_SERIES(1, 6) AS y
                        WHERE   y <> cy
                                AND content[y][cx] = test
                        LIMIT   1
                        ) vt (v)
                ON      v
                LEFT JOIN LATERAL
                        (
                        SELECT  TRUE
                        FROM    GENERATE_SERIES(1, 3) AS bx
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(1, 2) AS by
                        CROSS JOIN LATERAL
                                (VALUES ((cx - 1) / 3 * 3 + bx, (cy - 1) / 2 * 2 + by)) block (x, y)
                        WHERE   (x, y) <> (cx, cy)
                                AND content[y][x] = test
                        LIMIT   1
                        ) bt (b)
                ON      b
                WHERE   COALESCE(h, v, b) IS NULL
                ) pass
        CROSS JOIN LATERAL
                (
                SELECT  ARRAY_AGG(row) AS content
                FROM    GENERATE_SERIES(1, 6) y
                CROSS JOIN LATERAL
                        (
                        SELECT  ARRAY_AGG(CASE WHEN (x, y) = (cx, cy) THEN test ELSE content[y][x] END) AS row
                        FROM    GENERATE_SERIES(1, 6) x
                        ) x
                ) next
        CROSS JOIN LATERAL
                GENERATE_SERIES(1, CASE WHEN 0 = ANY(next.content) THEN 6 ELSE 1 END) next_test
        )
SELECT  content
FROM    loop
WHERE   0 <> ALL(content)