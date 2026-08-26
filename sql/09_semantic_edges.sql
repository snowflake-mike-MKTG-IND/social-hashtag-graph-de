-- Layer 9: the LATENT edge table, and the payoff of the whole pipeline.
--
-- Co-occurrence can only see hashtags that appeared together. Embeddings connect
-- hashtags that MEAN the same thing even when they never once co-occurred.
--
-- RELATIONSHIP_TYPE splits the two worlds:
--   OBSERVED  the graph already knew about this pair
--   LATENT    semantically close, zero co-occurrence -- invisible to the graph
--
-- LATENT pairs are the actionable output. Two audiences discussing the same thing
-- in non-overlapping vocabulary are separate communities that no co-occurrence
-- graph will ever connect. For a brand that is a content gap and a targeting
-- opportunity in one row.
--
-- Reference run surfaced these, all with ZERO co-occurrence:
--   starbucksorder   <-> starbuckssecretmenu   0.857
--   mycoffeeorder    <-> starbucksorder        0.847
--   starbuckshack    <-> starbuckssecretmenu   0.797
--   starbucksbarista <-> starbuckscoffee       0.789
--
-- COST WARNING: this pairwise join is O(n^2). Fine at a few thousand tags, not
-- fine at a hundred thousand. Layer 7 already filters to POST_CT >= 2; raise that
-- threshold before scaling, or use Cortex Search for approximate nearest neighbors.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.HASHTAG_SEMANTIC_EDGES
COMMENT = 'Layer 9 - semantic edges. Connects hashtags that mean the same thing but never co-occur.'
AS
SELECT a.HASHTAG AS HASHTAG_A, b.HASHTAG AS HASHTAG_B,
       ROUND(VECTOR_COSINE_SIMILARITY(a.EMBEDDING, b.EMBEDDING), 4) AS SEMANTIC_SIM,
       COALESCE(e.CO_POSTS, 0) AS CO_POSTS,
       COALESCE(e.JACCARD, 0)  AS JACCARD,
       CASE WHEN COALESCE(e.CO_POSTS,0) = 0 THEN 'LATENT' ELSE 'OBSERVED' END AS RELATIONSHIP_TYPE
FROM SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EMBEDDING a
JOIN SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EMBEDDING b ON a.HASHTAG < b.HASHTAG
LEFT JOIN SOCIAL_DE_DEMO.TIKTOK.HASHTAG_EDGES e
       ON e.HASHTAG_A = a.HASHTAG AND e.HASHTAG_B = b.HASHTAG;
