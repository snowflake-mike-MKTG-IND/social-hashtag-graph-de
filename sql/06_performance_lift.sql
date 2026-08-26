-- Layer 6: the business answer. Does carrying this hashtag correlate with
-- above-baseline performance?
--
-- Expressed as a ratio against the corpus mean so lift is legible with no
-- external benchmark. 1.0 = average, 2.0 = twice baseline.
--
-- This is correlational, not causal. A tag does not cause reach; it marks content
-- that got reach. Say that out loud when presenting.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_PERFORMANCE_LIFT
COMMENT = 'Layer 6 - does carrying this hashtag correlate with above-baseline performance?'
AS
WITH baseline AS (
    SELECT AVG(VIEWS) AS BASE_VIEWS, AVG(ENGAGEMENT_RATE) AS BASE_ER
    FROM SOCIAL_DE_DEMO.TIKTOK.STG_TIKTOK_POSTS
)
SELECT
    s.HASHTAG, s.POST_CT, c.CLUSTER_ANCHOR, c.DEGREE,
    ROUND(s.AVG_VIEWS_PER_POST)                        AS AVG_VIEWS,
    ROUND(DIV0(s.AVG_VIEWS_PER_POST, b.BASE_VIEWS), 2) AS VIEWS_LIFT_VS_BASELINE,
    ROUND(s.AVG_ENGAGEMENT_RATE, 4)                    AS AVG_ER,
    ROUND(DIV0(s.AVG_ENGAGEMENT_RATE, b.BASE_ER), 2)   AS ER_LIFT_VS_BASELINE
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS s
JOIN SOCIAL_DE_DEMO.TIKTOK.HASHTAG_CLUSTERS c ON c.HASHTAG = s.HASHTAG
CROSS JOIN baseline b
WHERE s.POST_CT >= 2;   -- single-post tags produce meaningless lift
