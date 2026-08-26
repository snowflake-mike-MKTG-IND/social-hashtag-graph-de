-- Layer 4: the OBSERVED edge table. Hashtag co-occurrence graph.
--
-- Metric guide:
--   JACCARD      symmetric overlap strength. 1.0 = always used together.
--   CONF_A_TO_B  directional: P(B | A). Asymmetric, and that asymmetry is useful.
--   LIFT         co-occurrence vs chance. > 1 = associated, ~1 = independent.
--   PMI          log(lift). Additive, better behaved for ranking.
--   COSINE       overlap normalized for volume imbalance.
--
-- Read JACCARD and LIFT together. A pair can have high lift but tiny Jaccard
-- (rare tags that always coincide), which is a different story than a high-Jaccard
-- high-volume pair.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES
COMMENT = 'Layer 4 - edge table: hashtag co-occurrence graph with Jaccard, lift, PMI, confidence.'
AS
WITH universe AS (
    SELECT COUNT(DISTINCT POST_ID) AS N FROM SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG
),
pairs AS (
    SELECT a.HASHTAG AS HASHTAG_A, b.HASHTAG AS HASHTAG_B, COUNT(DISTINCT a.POST_ID) AS CO_POSTS
    FROM SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG a
    JOIN SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG b
      ON a.POST_ID = b.POST_ID
     AND a.HASHTAG < b.HASHTAG   -- self-join guard: one row per unordered pair, no self-edges
    GROUP BY 1,2
)
SELECT
    p.HASHTAG_A, p.HASHTAG_B, p.CO_POSTS,
    sa.POST_CT AS A_POSTS, sb.POST_CT AS B_POSTS,
    ROUND(DIV0(p.CO_POSTS, sa.POST_CT + sb.POST_CT - p.CO_POSTS), 4)         AS JACCARD,
    ROUND(DIV0(p.CO_POSTS, sa.POST_CT), 4)                                  AS CONF_A_TO_B,
    ROUND(DIV0(p.CO_POSTS, sb.POST_CT), 4)                                  AS CONF_B_TO_A,
    ROUND(DIV0(p.CO_POSTS * u.N, sa.POST_CT * sb.POST_CT), 3)               AS LIFT,
    ROUND(LN(NULLIF(DIV0(p.CO_POSTS * u.N, sa.POST_CT * sb.POST_CT),0)), 3) AS PMI,
    ROUND(DIV0(p.CO_POSTS, SQRT(sa.POST_CT * sb.POST_CT)), 4)               AS COSINE
FROM pairs p
JOIN SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS sa ON sa.HASHTAG = p.HASHTAG_A
JOIN SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS sb ON sb.HASHTAG = p.HASHTAG_B
CROSS JOIN universe u;
