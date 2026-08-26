-- Layer 12: analyst entry points.
-- These are the queries that make the dataset approachable. Each one answers a
-- question an analyst would actually open the data to ask.

-- 1. Give me the map. Six doors instead of six hundred hashtags.
SELECT SEMANTIC_THEME, COUNT(*) AS TAGS, SUM(POST_CT) AS POSTS,
       ROUND(AVG(THEME_FIT),3) AS AVG_FIT,
       LISTAGG(HASHTAG, ', ') WITHIN GROUP (ORDER BY POST_CT DESC) AS MEMBERS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_SEMANTIC_CLUSTER
GROUP BY 1 ORDER BY POSTS DESC;

-- 2. What am I missing? Semantically identical tags that never co-occur.
--    This is the highest-value query in the file.
SELECT HASHTAG_A, HASHTAG_B, SEMANTIC_SIM, CO_POSTS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_SEMANTIC_EDGES
WHERE RELATIONSHIP_TYPE = 'LATENT' AND SEMANTIC_SIM > 0.6
ORDER BY SEMANTIC_SIM DESC LIMIT 25;

-- 3. Which tags are redundant? Jaccard near 1.0 means one creator's fixed tag
--    block, not a category insight. Collapse them before reporting.
SELECT HASHTAG_A, HASHTAG_B, CO_POSTS, JACCARD, LIFT
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES
WHERE JACCARD >= 0.8 AND CO_POSTS >= 3
ORDER BY JACCARD DESC, CO_POSTS DESC;

-- 4. Where is volume decoupled from performance? High usage, low reach.
SELECT HASHTAG, POST_CT, AVG_VIEWS, VIEWS_LIFT_VS_BASELINE, ER_LIFT_VS_BASELINE
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_PERFORMANCE_LIFT
WHERE POST_CT >= 4
ORDER BY VIEWS_LIFT_VS_BASELINE ASC LIMIT 15;

-- 5. What should we actually use? High reach, meaningful volume.
SELECT HASHTAG, POST_CT, AVG_VIEWS, VIEWS_LIFT_VS_BASELINE, CLUSTER_ANCHOR
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_PERFORMANCE_LIFT
WHERE POST_CT >= 3 AND VIEWS_LIFT_VS_BASELINE > 1.5
ORDER BY VIEWS_LIFT_VS_BASELINE DESC;

-- 6. Explore one tag. Its observed neighbors and its semantic neighbors,
--    side by side. The difference between the two lists is the insight.
SET focus_tag = 'secretmenu';

SELECT 'OBSERVED' AS SRC, HASHTAG_B AS RELATED, JACCARD AS SCORE, CO_POSTS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES WHERE HASHTAG_A = $focus_tag
UNION ALL
SELECT 'OBSERVED', HASHTAG_A, JACCARD, CO_POSTS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES WHERE HASHTAG_B = $focus_tag
UNION ALL
SELECT 'SEMANTIC', HASHTAG_B, SEMANTIC_SIM, CO_POSTS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_SEMANTIC_EDGES WHERE HASHTAG_A = $focus_tag
UNION ALL
SELECT 'SEMANTIC', HASHTAG_A, SEMANTIC_SIM, CO_POSTS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_SEMANTIC_EDGES WHERE HASHTAG_B = $focus_tag
ORDER BY SRC, SCORE DESC LIMIT 30;

-- 7. Data quality check. Tags with whitespace or odd characters are caption
--    fragments that leaked upstream. Co-occurrence is a good DQ detector.
SELECT HASHTAG, POST_CT
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS
WHERE HASHTAG LIKE '% %' OR NOT HASHTAG RLIKE '^[a-z0-9_]+$'
ORDER BY POST_CT DESC;
