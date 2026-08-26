-- Layer 3: node table. Volume, reach and engagement per hashtag.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS
COMMENT = 'Layer 3 - node table: volume, reach and engagement per hashtag.'
AS
WITH base AS (
    SELECT COUNT(DISTINCT POST_ID) AS TOTAL_POSTS FROM SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG
)
SELECT
    ph.HASHTAG,
    MAX(ph.HASHTAG_RAW)                             AS HASHTAG_DISPLAY,
    COUNT(DISTINCT ph.POST_ID)                      AS POST_CT,
    DIV0(COUNT(DISTINCT ph.POST_ID), b.TOTAL_POSTS) AS POST_SHARE,
    SUM(ph.VIEWS)                                   AS TOTAL_VIEWS,
    SUM(ph.ENGAGEMENTS)                             AS TOTAL_ENGAGEMENTS,
    AVG(ph.VIEWS)                                   AS AVG_VIEWS_PER_POST,
    AVG(ph.ENGAGEMENT_RATE)                         AS AVG_ENGAGEMENT_RATE,
    MIN(ph.PUBLISHED_WEEK)                          AS FIRST_SEEN_WEEK,
    MAX(ph.PUBLISHED_WEEK)                          AS LAST_SEEN_WEEK
FROM SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG ph
CROSS JOIN base b
GROUP BY ph.HASHTAG, b.TOTAL_POSTS;
