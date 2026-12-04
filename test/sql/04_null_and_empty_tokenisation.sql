-- The empty-tokenisation contract, decided rather than inherited.
--
-- Text with no in-vocabulary tokens is a zero vector of full width. SQL NULL is
-- a different case and propagates. Absence of a value is not a value that
-- carries no signal, and a caller wanting one behaviour for both asks for it
-- with coalesce.

CREATE TABLE width AS
    SELECT CAST(regexp_extract(subtoken_version(), 'dim (\d+)', 1) AS BIGINT) AS n;

SELECT must('subtoken_embed(NULL) is NULL', subtoken_embed(NULL) IS NULL);

SELECT must('the empty string is a full-width vector',
    len(subtoken_embed('')) = (SELECT n FROM width));
SELECT must('the empty string is the zero vector',
    list_min(subtoken_embed('')) = 0 AND list_max(subtoken_embed('')) = 0);

SELECT must('whitespace only is the zero vector',
    list_min(subtoken_embed('   ')) = 0 AND list_max(subtoken_embed('   ')) = 0
    AND len(subtoken_embed('   ')) = (SELECT n FROM width));

-- Runic and alchemical characters: outside this vocabulary, so the tokenizer
-- produces only unknown tokens and the mean is over nothing.
SELECT must('text of tokens outside the vocabulary is the zero vector',
    list_min(subtoken_embed(chr(5792) || chr(5794) || chr(5798))) = 0
    AND list_max(subtoken_embed(chr(5792) || chr(5794) || chr(5798))) = 0
    AND len(subtoken_embed(chr(5792) || chr(5794) || chr(5798))) = (SELECT n FROM width));

SELECT must('ordinary text is not the zero vector',
    list_max(subtoken_embed('a foundry casting valve bodies')) > 0);

SELECT must('coalesce is how a caller asks for the zero vector on a missing value',
    list_min(subtoken_embed(coalesce(CAST(NULL AS VARCHAR), ''))) = 0
    AND list_max(subtoken_embed(coalesce(CAST(NULL AS VARCHAR), ''))) = 0
    AND len(subtoken_embed(coalesce(CAST(NULL AS VARCHAR), ''))) = (SELECT n FROM width));

-- A NULL in the middle of a chunk must not shift the vectors either side of it.
CREATE TABLE mixed AS SELECT * FROM (VALUES
    (1, 'a maker of industrial fasteners'),
    (2, CAST(NULL AS VARCHAR)),
    (3, 'a bonded warehouse operator'),
    (4, ''),
    (5, 'a regional commercial lender')
) AS v(id, s);

CREATE TABLE embedded AS SELECT id, subtoken_embed(s) AS vec FROM mixed;

SELECT must('the NULL row is NULL and its neighbours are untouched',
    (SELECT count(*) FROM embedded WHERE
         (id = 1 AND vec IS DISTINCT FROM subtoken_embed('a maker of industrial fasteners'))
      OR (id = 2 AND vec IS NOT NULL)
      OR (id = 3 AND vec IS DISTINCT FROM subtoken_embed('a bonded warehouse operator'))
      OR (id = 4 AND (list_min(vec) <> 0 OR list_max(vec) <> 0))
      OR (id = 5 AND vec IS DISTINCT FROM subtoken_embed('a regional commercial lender'))
    ) = 0);

SELECT must('every non-NULL row has the full width',
    (SELECT count(*) FROM embedded WHERE vec IS NOT NULL AND len(vec) <> (SELECT n FROM width)) = 0);

-- subtoken_is_truncated over a nullable column. The constant
-- subtoken_is_truncated(NULL) only ever probes the first row of the first
-- chunk, so a writer that marked NULL there alone would answer false for every
-- later NULL and count a missing description as a complete one. The NULLs here
-- sit after the first row, between rows of both verdicts, and in a later chunk:
-- DuckDB's standard vector size is 2048 rows, and the scan below is 5,000.
CREATE TABLE nullable_descriptions AS
    SELECT i,
           CASE WHEN i % 7 = 3 THEN CAST(NULL AS VARCHAR)
                WHEN i % 7 = 5 THEN repeat('ok ', 600) || 'marker'
                WHEN i % 7 = 6 THEN ''
                ELSE 'a regional commercial lender'
           END AS s
    FROM range(5000) r(i);

CREATE TABLE nullable_verdicts AS
    SELECT i, s, subtoken_is_truncated(s) AS clipped FROM nullable_descriptions;

SELECT must('the first row is not NULL, so the constant probe above is not what this tests',
    (SELECT s FROM nullable_descriptions WHERE i = 0) IS NOT NULL);
SELECT must('there are NULL rows past the first chunk',
    (SELECT count(*) FROM nullable_descriptions WHERE s IS NULL AND i >= 2048) > 0);
SELECT must('every NULL row is reported NULL, not false',
    (SELECT count(*) FROM nullable_verdicts WHERE s IS NULL AND clipped IS NOT NULL) = 0);
SELECT must('no non-NULL row is reported NULL',
    (SELECT count(*) FROM nullable_verdicts WHERE s IS NOT NULL AND clipped IS NULL) = 0);
SELECT must('each non-NULL row carries its own verdict either side of a NULL',
    (SELECT count(*) FROM nullable_verdicts WHERE s IS NOT NULL
       AND clipped <> (i % 7 = 5)) = 0);
SELECT must('a count of complete descriptions leaves the missing ones out',
    (SELECT count(*) FROM nullable_verdicts WHERE NOT clipped)
    = (SELECT count(*) FROM nullable_descriptions WHERE s IS NOT NULL AND i % 7 <> 5));
