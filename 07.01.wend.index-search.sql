SELECT  *
FROM    (
        VALUES
        ('TEST'),
        ('DEST'),
        ('XEST')
        ) AS q(new_word)
WHERE   (
        SELECT  word
        FROM    sowpods
        WHERE   word >= new_word
        ORDER BY
                word
        LIMIT 1
        ) ^@ new_word