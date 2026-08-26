-- Layer 8: materialized vectors.
--
-- AI_EMBED is a model call. Persist the output as a TABLE, never a view, and
-- never compute embeddings inline in a dashboard query.
--
-- snowflake-arctic-embed-l-v2.0 returns 1024 dimensions.
CREATE OR REPLACE TABLE SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EMBEDDING
COMMENT = 'Layer 8 - materialized vectors. Persist them; do not compute inline.'
AS
SELECT HASHTAG, POST_CT, CONTEXT_DOC,
       AI_EMBED('snowflake-arctic-embed-l-v2.0', CONTEXT_DOC) AS EMBEDDING,
       CURRENT_TIMESTAMP() AS EMBEDDED_AT
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_CONTEXT_DOC;

-- Incremental refresh pattern: only embed tags that are new or whose context
-- document has changed. Run on a schedule rather than rebuilding the table.
--
-- MERGE INTO SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EMBEDDING tgt
-- USING SOCIAL_DE_DEMO.TIKTOK.HASHTAG_CONTEXT_DOC src
--   ON tgt.HASHTAG = src.HASHTAG
-- WHEN MATCHED AND tgt.CONTEXT_DOC <> src.CONTEXT_DOC THEN UPDATE SET
--     tgt.CONTEXT_DOC = src.CONTEXT_DOC,
--     tgt.POST_CT     = src.POST_CT,
--     tgt.EMBEDDING   = AI_EMBED('snowflake-arctic-embed-l-v2.0', src.CONTEXT_DOC),
--     tgt.EMBEDDED_AT = CURRENT_TIMESTAMP()
-- WHEN NOT MATCHED THEN INSERT (HASHTAG, POST_CT, CONTEXT_DOC, EMBEDDING, EMBEDDED_AT)
--   VALUES (src.HASHTAG, src.POST_CT, src.CONTEXT_DOC,
--           AI_EMBED('snowflake-arctic-embed-l-v2.0', src.CONTEXT_DOC), CURRENT_TIMESTAMP());
