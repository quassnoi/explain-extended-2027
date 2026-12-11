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

WITH    RECURSIVE
        field (content) AS
        (
        -- Format: Y_XXXX
        -- 0_XXXX = XXXX (number tile)
        -- 1_XXXX = +XXXX (plus wildcard)
        -- 2_XXXX = ×XXXX (multiply wildcard)
        VALUES  (
                ARRAY[
                ARRAY[01, 01, 01, 01],
                ARRAY[08, 04, 02, 01],
                ARRAY[16, 16, 04, 01],
                ARRAY[02, 02, 02, 02]
                ]
                )
        ),
        main AS
        (
        SELECT  height, width, l.*
        FROM    field
        CROSS JOIN LATERAL
                (SELECT ARRAY_LENGTH(content, 1) AS height, ARRAY_LENGTH(content, 2) AS width)
        CROSS JOIN LATERAL
                (
                SELECT  SUM(CASE WHEN cell > 0 THEN 1 END) AS tile_count
                FROM    UNNEST(content) cell
                ) tc
        CROSS JOIN LATERAL
                (
                WITH    RECURSIVE
                        loop AS
                        (
                        SELECT  content, tile_count AS remaining, ARRAY[]::INT[] AS moves, 0 AS p_minvalue
                        UNION ALL
                        SELECT  new_content, remaining - 1,
                                moves || ARRAY[ARRAY[x - 1, y - 1, direction]], minvalue
                        FROM    loop
                        CROSS JOIN LATERAL
                                (
                                SELECT  MIN(value) AS minvalue
                                FROM    UNNEST(content) value
                                WHERE   value > 0
                                        AND value / 10000 = 0
                                ) mv
                        CROSS JOIN
                                GENERATE_SERIES(1, height) y
                        CROSS JOIN
                                GENERATE_SERIES(1, width) x
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(0, 3) direction
                        JOIN LATERAL
                                (
                                SELECT  x + CASE direction WHEN 1 THEN 1 WHEN 3 THEN -1 ELSE 0 END AS nx,
                                        y + CASE direction WHEN 0 THEN -1 WHEN 2 THEN 1 ELSE 0 END AS ny
                                ) n
                        ON      nx BETWEEN 1 AND width
                                AND ny BETWEEN 1 AND height
                        CROSS JOIN LATERAL
                                (SELECT content[y][x] AS this, content[ny][nx] AS other) tiles
                        JOIN LATERAL
                                (
                                SELECT  this / 10000 AS this_op, other / 10000 AS other_op,
                                        this % 10000 AS this_value, other % 10000 AS other_value
                                ) vals
                        -- Optimization 3: we only consider the moves involving lowermost numeric cells
                        ON      this = minvalue OR other = minvalue
                        JOIN LATERAL
                                (
                                SELECT  CASE (LEAST(this_op, other_op), GREATEST(this_op, other_op))
                                        WHEN (0, 0) THEN CASE WHEN this_value = other_value THEN this_value + other_value END
                                        WHEN (0, 1) THEN this_value + other_value
                                        WHEN (0, 2) THEN this_value * other_value
                                        END AS new_value
                                ) nv
                        ON      new_value IS NOT NULL
                        CROSS JOIN LATERAL
                                (
                                SELECT  ARRAY_AGG(row) AS new_content,
                                        SUM(cnt) AS cnt
                                FROM    GENERATE_SERIES(1, height) cy
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  ARRAY_AGG(
                                                CASE (cx, cy)
                                                WHEN (nx, ny) THEN new_value
                                                WHEN (x, y) THEN 0
                                                ELSE content[cy][cx]
                                                END) row,
                                                COUNT(CASE WHEN content[cy][cx] > 0 THEN 1 END) AS cnt
                                        FROM    GENERATE_SERIES(1, width) cx
                                        )
                                ) nc
                        WHERE   NOT EXISTS
                                (
                                SELECT
                                FROM    GENERATE_SERIES(1, height) y
                                CROSS JOIN LATERAL
                                        GENERATE_SERIES(1, width) x
                                WHERE   new_content[y][x] > 0
                                        AND NOT EXISTS
                                        (
                                        SELECT
                                        FROM    GENERATE_SERIES(0, 3) direction
                                        CROSS JOIN LATERAL
                                                (
                                                SELECT  x + CASE direction WHEN 1 THEN 1 WHEN 3 THEN -1 ELSE 0 END AS nx,
                                                        y + CASE direction WHEN 0 THEN -1 WHEN 2 THEN 1 ELSE 0 END AS ny
                                                ) n
                                        CROSS JOIN LATERAL
                                                (SELECT new_content[y][x] AS this, new_content[ny][nx] AS other) tiles
                                        CROSS JOIN LATERAL
                                                (
                                                SELECT  this / 10000 AS this_op, other / 10000 AS other_op,
                                                        this % 10000 AS this_value, other % 10000 AS other_value
                                                ) vals
                                        -- Optimizations 1 and 2: if all the bordering cells are empty or larger than the current one,
                                        -- shortcut to dead-end
                                        WHERE   CASE
                                                WHEN this_op > 0 THEN other_op = 0 AND other_value > 0
                                                WHEN this_op = 0 THEN other_op > 0 OR other_value BETWEEN 1 AND this_value
                                                END
                                        )
                                        AND remaining > 2
                                )
                        )
                SELECT  *
                FROM    loop
                ) AS l
        ),
        solution AS
        (
        SELECT  moves, height, width, content
        FROM    main
        WHERE   remaining = 1
        LIMIT 1
        )
SELECT  STRING_AGG(COALESCE(digit, ' '), '') AS row
FROM    solution
CROSS JOIN
        GENERATE_SERIES(1, height * 2 - 1) AS cy
CROSS JOIN
        GENERATE_SERIES(1, width * 2 - 1) AS cx
LEFT JOIN LATERAL
        (
        SELECT  cells.*
        FROM    (
                SELECT  moves[step][1] AS x,
                        moves[step][2] AS y,
                        moves[step][3] AS direction,
                        step
                FROM    GENERATE_SERIES(1, ARRAY_LENGTH(moves, 1)) step
                ) AS tiles
        CROSS JOIN LATERAL
                (
                SELECT  x * 2 + 1 AS cx,
                        y * 2 + 1 AS cy,
                        CHR(step + CASE WHEN step < 10 THEN 48 ELSE 55 END) AS digit
                UNION ALL
                SELECT  x * 2 + 1 + CASE direction WHEN 1 THEN 1 WHEN 3 THEN -1 ELSE 0 END AS cx,
                        y * 2 + 1 + CASE direction WHEN 0 THEN -1 WHEN 2 THEN 1 ELSE 0 END AS cy,
                        CASE direction WHEN 0 THEN '↑' WHEN 1 THEN '→' WHEN 2 THEN '↓' WHEN 3 THEN '←' END AS digit
                ) AS cells
        UNION ALL
        SELECT  ((position - 1) % width) * 2 + 1 AS cx,
                ((position - 1) / width) * 2 + 1 AS cy,
                '🏆' AS digit
        FROM    UNNEST(content) WITH ORDINALITY q (tile, position)
        WHERE   tile > 0
        ) c
USING   (cx, cy)
GROUP BY
        cy
ORDER BY
        cy
