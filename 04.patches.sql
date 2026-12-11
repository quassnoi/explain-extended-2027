/* Copy-paste for easier field setup
                ARRAY[
                ARRAY[000, 000, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 000, 000]
                ]
*/

WITH    RECURSIVE
        field (content) AS
        (
        VALUES  (
                -- 1xx: □
                -- 2xx: ▯
                -- 3xx: ▭
                -- 4xx: ✙
                ARRAY[
                ARRAY[404, 000, 000, 000, 404, 000, 000],
                ARRAY[000, 104, 000, 104, 000, 000, 000],
                ARRAY[000, 000, 404, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 000, 000, 000],
                ARRAY[000, 000, 000, 000, 100, 000, 000],
                ARRAY[000, 000, 000, 100, 000, 200, 000],
                ARRAY[000, 000, 100, 000, 000, 000, 300]
                ]
                )
        ),
        cells AS
        (
        SELECT  x, y, shape, target
        FROM    field
        CROSS JOIN LATERAL
                GENERATE_SERIES(1, ARRAY_LENGTH(content, 1)) y
        CROSS JOIN LATERAL
                GENERATE_SERIES(1, ARRAY_LENGTH(content, 2)) x
        CROSS JOIN LATERAL
                (SELECT content[y][x]) c (cell)
        CROSS JOIN LATERAL
                (
                VALUES
                        (
                        (cell / 100),
                        (cell % 100)
                        )
                ) vars (shape, target)
        WHERE   cell > 0
        ),
        main AS
        (
        SELECT  cell_count, f.*, l.*
        FROM    (
                SELECT  COUNT(*) AS cell_count,
                        ARRAY_AGG(ARRAY[x, y]) AS centers,
                        ARRAY_AGG(shape) AS shapes,
                        ARRAY_AGG(target) AS targets,
                        ARRAY_AGG(ARRAY[x, y, x + 1, y + 1]) AS rectangles
                FROM    cells
                ) c
        CROSS JOIN LATERAL
                (
                SELECT  ARRAY_LENGTH(content, 1) field_height, ARRAY_LENGTH(content, 2) field_width
                FROM    field
                ) f
        CROSS JOIN LATERAL
                (
                WITH    RECURSIVE
                        loop AS
                        (
                        SELECT  rectangles,
                                1 AS number,
                                0 AS nwidth,
                                0 AS nheight,
                                0 AS ncx,
                                0 AS ncy,
                                0 AS ndx,
                                0 AS ndy
                        UNION ALL
                        SELECT  new_rectangles, number + 1, q3.w, q3.h,
                                cx, cy, dx, dy
                        FROM    loop
                        CROSS JOIN LATERAL
                                (
                                SELECT  rectangle.*
                                FROM    (
                                        SELECT  rectangles[number][1] AS rbx,
                                                rectangles[number][2] AS rby,
                                                rectangles[number][3] AS rex,
                                                rectangles[number][4] AS rey
                                        ) rectangle
                                WHERE   (rex - rbx, rey - rby) = (1, 1)
                                LIMIT   1
                                ) q
                        CROSS JOIN LATERAL
                                (
                                SELECT  centers[number][1] AS cx,
                                        centers[number][2] AS cy,
                                        shapes[number] AS shape,
                                        targets[number] AS target
                                ) q2
                        CROSS JOIN LATERAL
                                (
                                SELECT  w, h
                                FROM    (
                                        SELECT  w, target / w AS h
                                        FROM    GENERATE_SERIES(1, target) w
                                        WHERE   target % w = 0
                                        UNION ALL
                                        SELECT  w, h
                                        FROM    GENERATE_SERIES(1, field_width) w
                                        CROSS JOIN LATERAL
                                                GENERATE_SERIES(1, field_height) h
                                        WHERE   target = 0
                                                AND (w > 1 OR h > 1)
                                        ) q
                                WHERE   CASE shape
                                        WHEN 1 THEN
                                                w = h
                                        WHEN 2 THEN
                                                w < h
                                        WHEN 3 THEN
                                                w > h
                                        WHEN 4 THEN
                                                TRUE
                                        END
                                ) q3
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(0, h - 1) AS dy
                        CROSS JOIN LATERAL
                                GENERATE_SERIES(0, w - 1) AS dx
                        CROSS JOIN LATERAL
                                (
                                SELECT  cx - dx AS nrbx,
                                        cy - dy AS nrby,
                                        cx - dx + w AS nrex,
                                        cy - dy + h AS nrey
                                ) n
                        CROSS JOIN LATERAL
                                (
                                SELECT  ARRAY_AGG(
                                        CASE current
                                        WHEN number THEN
                                                ARRAY[nrbx, nrby, nrex, nrey]
                                        ELSE    ARRAY[
                                                rectangles[current][1],
                                                rectangles[current][2],
                                                rectangles[current][3],
                                                rectangles[current][4]
                                                ]
                                        END
                                        )
                                FROM    GENERATE_SERIES(1, cell_count) AS current
                                ) r (new_rectangles)
                        WHERE   nrbx >= 1
                                AND nrex <= field_width + 1
                                AND nrby >= 1
                                AND nrey <= field_height + 1
                                AND NOT EXISTS
                                (
                                SELECT
                                FROM    GENERATE_SERIES(1, cell_count) AS other
                                CROSS JOIN LATERAL
                                        (
                                        SELECT  rectangles[other][1] AS orbx,
                                                rectangles[other][2] AS orby,
                                                rectangles[other][3] AS orex,
                                                rectangles[other][4] AS orey
                                        ) rectangle
                                WHERE   other <> number
                                        AND nrbx < orex
                                        AND nrex > orbx
                                        AND nrby < orey
                                        AND nrey > orby
                                )
                        )
                SELECT  *
                FROM    loop
                ) AS l
        ),
        solution AS
        (
        SELECT  rectangles, cell_count, field_width, field_height
        FROM    main
        CROSS JOIN LATERAL
                (
                SELECT  SUM((rectangles[number][3] - rectangles[number][1]) * (rectangles[number][4] - rectangles[number][2]))
                FROM    GENERATE_SERIES(1, cell_count) AS number
                ) a (area)
        WHERE   number = cell_count + 1
                AND area = field_width * field_height
        )
SELECT  line
FROM    solution
CROSS JOIN LATERAL
        GENERATE_SERIES(1, field_height) AS y
CROSS JOIN LATERAL
        (
        SELECT  STRING_AGG(COALESCE(symbol, '_'), '') AS line
        FROM    GENERATE_SERIES(1, field_width) AS x
        LEFT JOIN LATERAL
                (
                SELECT  CHR(47 + number::INT) AS symbol
                FROM    GENERATE_SERIES(1, cell_count) number
                WHERE   x >= rectangles[number][1]
                        AND y >= rectangles[number][2]
                        AND x < rectangles[number][3]
                        AND y < rectangles[number][4]
                LIMIT 1
                )
        ON      TRUE
        ) x
