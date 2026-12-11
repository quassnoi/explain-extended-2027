/* Copy-paste for easier field setup
                '
                ________
                ________
                ________
                ________
                ________
                ________
                ________
                ________
                '
*/
WITH    RECURSIVE
        distribution (lengths) AS (VALUES (ARRAY[2, 3, 4, 15, 14, 5, 13, 12, 6, 11, 7, 10, 8, 9])),
        field (field, solution_lengths) AS
        (
        VALUES  (
                '
                _DEC_
                DE_KD
                AFORR
                RG_WA
                _HSA_
                ',
                ARRAY[3, 4, 5, 7]
                )
        ),
        sorted_lengths (solution_lengths_sorted) AS
        (
        SELECT  ARRAY_AGG(len ORDER BY rn)
        FROM    field
        CROSS JOIN LATERAL
                UNNEST(solution_lengths) len
        CROSS JOIN
                distribution
        JOIN LATERAL
                UNNEST(lengths) WITH ORDINALITY l (len, rn)
        USING   (len)
        ),
        field_normalized (field) AS
        (
        SELECT  STRING_AGG(row2, '' ORDER BY y) AS field,
                MAX(LENGTH(row2)) AS width,
                COUNT(*)::INT AS height
        FROM    field
        JOIN LATERAL
                REGEXP_SPLIT_TO_TABLE(field, '\n') WITH ORDINALITY row1 (row1, y)
        ON      row1 ~ E'\\w'
        CROSS JOIN LATERAL
                REGEXP_REPLACE(row1, E'\\W*', '', 'g') AS row2
        ),
        main AS
        (
        SELECT  l.*, ARRAY_LENGTH(solution_lengths_sorted, 1) AS solution_count
        FROM    field_normalized fn
        CROSS JOIN LATERAL
                (SELECT solution_lengths_sorted FROM sorted_lengths)
        CROSS JOIN LATERAL
                (
                WITH    RECURSIVE
                        loop AS
                        (
                        SELECT  fn.field, ARRAY[]::TEXT[] AS solutions
                        UNION ALL
                        SELECT  current_solution.field, solutions || current_solution.word
                        FROM    loop
                        CROSS JOIN LATERAL
                                (SELECT solution_lengths_sorted[COALESCE(ARRAY_LENGTH(solutions, 1), 0) + 1]) AS sl (solution_length)
                        CROSS JOIN LATERAL
                                (
                                WITH    RECURSIVE
                                        partial AS
                                        (
                                        SELECT  letter AS word, x, y, OVERLAY(loop.field PLACING '_' FROM position FOR 1) AS field
                                        FROM    GENERATE_SERIES(0, width - 1) x
                                        CROSS JOIN
                                                GENERATE_SERIES(0, height - 1) y
                                        CROSS JOIN LATERAL
                                                (SELECT y * width + x + 1) AS p(position)
                                        CROSS JOIN
                                                SUBSTRING(loop.field FROM position FOR 1) AS letter
                                        WHERE   letter <> '_'
                                        UNION ALL
                                        SELECT  new_word, nx, ny, OVERLAY(partial.field PLACING '_' FROM position FOR 1) AS field
                                        FROM    partial
                                        JOIN LATERAL
                                                (
                                                VALUES
                                                (x - 1, y),
                                                (x, y - 1),
                                                (x + 1, y),
                                                (x, y + 1)
                                                ) n (nx, ny)
                                        ON      nx BETWEEN 0 AND width - 1
                                                AND ny BETWEEN 0 AND height - 1
                                        CROSS JOIN LATERAL
                                                (SELECT ny * width + nx + 1) AS p (position)
                                        CROSS JOIN
                                                SUBSTRING(field FROM position FOR 1) AS letter
                                        CROSS JOIN LATERAL
                                                (SELECT word || letter) AS nw(new_word)
                                        WHERE   letter <> '_'
                                                AND
                                                CASE
                                                WHEN LENGTH(new_word) < solution_length THEN
                                                        (
                                                        SELECT  sowpods.word
                                                        FROM    sowpods
                                                        WHERE   sowpods.word >= new_word
                                                        ORDER BY
                                                                sowpods.word
                                                        LIMIT 1
                                                        ) ^@ new_word
                                                WHEN LENGTH(new_word) = solution_length THEN
                                                        EXISTS
                                                        (
                                                        SELECT  sowpods.word
                                                        FROM    sowpods
                                                        WHERE   sowpods.word = new_word
                                                        )
                                                END
                                        )
                                SELECT  word, field
                                FROM    partial
                                WHERE   LENGTH(word) = solution_length
                                ) current_solution
                        )
                SELECT  *
                FROM    loop
                ) l
        ),
        solution AS
        (
        SELECT  *
        FROM    main
        WHERE   ARRAY_LENGTH(solutions, 1) = solution_count
        )
SELECT  word
FROM    solution
CROSS JOIN LATERAL
        UNNEST(solutions) word