-- Layer 10: semantic themes. This is what makes the data approachable.
--
-- Seeds = the highest-volume hashtags. Every tag is then assigned to its nearest
-- seed by cosine similarity. Deterministic, pure SQL, no training step.
--
-- THEME_FIT is as important as the assignment itself. Low average fit means the
-- cluster has no shared meaning and should be split or discarded rather than
-- trusted. In the reference run the 'fyp' theme scored 0.652 -- correctly, because
-- it is a grab-bag of generic reach tags -- while 'coffeetiktok' scored 0.865.
--
-- Tune the seed count to the number of doors you want to give an analyst. Six is
-- a reasonable default; it turned 576 raw hashtags into six navigable themes.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_SEMANTIC_CLUSTER
COMMENT = 'Layer 10 - semantic themes via nearest-seed assignment. Deterministic, no training step.'
AS
WITH seeds AS (
    SELECT HASHTAG, EMBEDDING
    FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EMBEDDING
    ORDER BY POST_CT DESC, HASHTAG
    LIMIT 6
),
assign AS (
    SELECT e.HASHTAG, e.POST_CT, s.HASHTAG AS THEME_SEED,
           VECTOR_COSINE_SIMILARITY(e.EMBEDDING, s.EMBEDDING) AS SIM,
           ROW_NUMBER() OVER (PARTITION BY e.HASHTAG
                              ORDER BY VECTOR_COSINE_SIMILARITY(e.EMBEDDING, s.EMBEDDING) DESC) AS RN
    FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EMBEDDING e
    CROSS JOIN seeds s
)
SELECT HASHTAG, POST_CT,
       THEME_SEED       AS SEMANTIC_THEME,
       ROUND(SIM,4)     AS THEME_FIT,
       CASE WHEN SIM < 0.55 THEN 'WEAK_FIT_REVIEW' ELSE 'OK' END AS FIT_FLAG
FROM assign
WHERE RN = 1;
