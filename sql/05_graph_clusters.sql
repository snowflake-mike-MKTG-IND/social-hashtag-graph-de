-- Layer 5: observed communities. Single-pass label propagation in pure SQL.
-- Each hashtag is assigned to the highest-volume hub it co-occurs with most strongly.
-- No graph engine, no training step, fully deterministic.
--
-- Note this is deliberately simple. For true community detection (Louvain, connected
-- components) run Snowpark, but this covers the "give the analyst a starting point"
-- requirement at a fraction of the complexity.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_CLUSTERS
COMMENT = 'Layer 5 - community detection: each hashtag assigned to its strongest high-volume hub.'
AS
WITH directed AS (
    -- symmetrize the edge list so every node sees all its neighbors
    SELECT HASHTAG_A AS TAG, HASHTAG_B AS NEIGHBOR, JACCARD, CO_POSTS FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES
    UNION ALL
    SELECT HASHTAG_B AS TAG, HASHTAG_A AS NEIGHBOR, JACCARD, CO_POSTS FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES
),
ranked AS (
    SELECT d.TAG, d.NEIGHBOR, d.JACCARD, d.CO_POSTS, s.POST_CT AS NEIGHBOR_POSTS,
           ROW_NUMBER() OVER (PARTITION BY d.TAG
                              ORDER BY s.POST_CT DESC, d.CO_POSTS DESC, d.NEIGHBOR) AS RN
    FROM directed d
    JOIN SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS s ON s.HASHTAG = d.NEIGHBOR
)
SELECT
    st.HASHTAG,
    st.POST_CT,
    COALESCE(r.NEIGHBOR, st.HASHTAG) AS CLUSTER_ANCHOR,
    COUNT(d2.NEIGHBOR)               AS DEGREE,
    CASE WHEN r.NEIGHBOR IS NULL THEN 'ISOLATED' ELSE 'CONNECTED' END AS NODE_STATUS
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_STATS st
LEFT JOIN ranked r   ON r.TAG  = st.HASHTAG AND r.RN = 1
LEFT JOIN directed d2 ON d2.TAG = st.HASHTAG
GROUP BY st.HASHTAG, st.POST_CT, r.NEIGHBOR;
