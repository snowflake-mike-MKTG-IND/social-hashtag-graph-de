-- Layer 7: THE STEP MOST TEAMS SKIP.
--
-- Do not embed the bare hashtag token. AI_EMBED('...', 'fyp') is close to
-- meaningless -- the token carries no semantics on its own, the vector is noise,
-- and the resulting clusters look arbitrary. This is the single most common reason
-- embedding projects on social data underperform.
--
-- Instead synthesize a context document per hashtag: its top co-occurring
-- neighbors plus a sample of the captions it appears in. Embed THAT. The vector
-- then encodes how the tag is actually used in the wild.
--
-- Produces text like:
--   "Hashtag: #fyp. Frequently used with: coffeetiktok, starbucks, barista.
--    Example captions: trying the viral starbucks order everyone..."
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_CONTEXT_DOC
COMMENT = 'Layer 7 - embed a hashtag with its CONTEXT, not the bare token.'
AS
WITH neighbors AS (
    SELECT TAG, LISTAGG(NEIGHBOR, ', ') WITHIN GROUP (ORDER BY CO_POSTS DESC) AS NEIGHBOR_LIST
    FROM (
        SELECT HASHTAG_A AS TAG, HASHTAG_B AS NEIGHBOR, CO_POSTS,
               ROW_NUMBER() OVER (PARTITION BY HASHTAG_A ORDER BY CO_POSTS DESC) RN
        FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES
        UNION ALL
        SELECT HASHTAG_B, HASHTAG_A, CO_POSTS,
               ROW_NUMBER() OVER (PARTITION BY HASHTAG_B ORDER BY CO_POSTS DESC)
        FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES
    ) WHERE RN <= 8    -- cap neighbors so high-degree hubs do not dominate the doc
    GROUP BY TAG
),
captions AS (
    SELECT ph.HASHTAG,
           LISTAGG(LEFT(p.CAPTION, 180), ' | ') WITHIN GROUP (ORDER BY p.VIEWS DESC) AS CAPTION_SAMPLE
    FROM SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG ph
    JOIN SOCIAL_DE_DEMO.TIKTOK.STG_TIKTOK_POSTS p ON p.POST_ID = ph.POST_ID
    WHERE p.CAPTION IS NOT NULL
    GROUP BY ph.HASHTAG
)
SELECT s.HASHTAG, s.POST_CT,
       'Hashtag: #' || s.HASHTAG
       || '. Frequently used with: ' || COALESCE(n.NEIGHBOR_LIST, 'none')
       || '. Example captions: ' || COALESCE(LEFT(c.CAPTION_SAMPLE, 900), 'none') AS CONTEXT_DOC
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS s
LEFT JOIN neighbors n ON n.TAG = s.HASHTAG
LEFT JOIN captions  c ON c.HASHTAG = s.HASHTAG
WHERE s.POST_CT >= 2;   -- long tail is noise; also controls embedding cost
