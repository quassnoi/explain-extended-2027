WITH    field (content) AS
        (
        VALUES  (
                -- Constraints (top and left) are represented by the first two digits of the cell like this:
                -- ↑_←_X
                -- 1 =
                -- 2 ×
                -- 1 ☀️
                -- 2 🌙
                ARRAY[
                ARRAY[0_0_2, 0_0_0, 0_0_0, 0_0_0, 0_1_0, 0_2_0],
                ARRAY[0_0_0, 0_0_2, 0_0_0, 0_0_0, 0_0_0, 1_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_2, 0_0_0, 0_0_0, 2_0_0],
                ARRAY[0_0_0, 0_0_0, 0_0_0, 0_0_2, 0_0_0, 0_0_0],
                ARRAY[1_0_0, 0_0_0, 0_0_0, 0_0_0, 0_0_1, 0_0_0],
                ARRAY[2_0_0, 0_1_0, 0_2_0, 0_0_0, 0_0_0, 0_0_1]
                ]
                )
        )
SELECT  solution
FROM    field
CROSS JOIN LATERAL
        (
        SELECT  STRING_AGG(row, E'\n') AS solution
        FROM    GENERATE_SERIES(1, ARRAY_LENGTH(content, 1)) AS y
        CROSS JOIN LATERAL
                (
                SELECT  STRING_AGG(CASE content[y][x] % 10 WHEN 1 THEN '☀️' WHEN 2 THEN '🌙' ELSE ' ' END, '') row
                FROM    GENERATE_SERIES(1, ARRAY_LENGTH(content, 2)) AS x
                ) rows
        ) solutions
