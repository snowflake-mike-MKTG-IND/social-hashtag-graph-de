-- Layer 2: THE PIVOTAL STEP. Explode hashtags to their own grain.
-- Relationship mapping is impossible until this table exists.
--
-- If your hashtags arrive as a delimited string or JSON array rather than a
-- normalized tag table, replace the joins below with one of these:
--   , LATERAL FLATTEN(input => p.HASHTAGS)                 -- JSON array
--   , LATERAL SPLIT_TO_TABLE(p.HASHTAG_STRING, ',')        -- delimited string
-- Everything from layer 3 onward is unchanged.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG
COMMENT = 'Layer 2 - bridge table: one row per (post, hashtag). Makes graph analysis possible.'
AS
SELECT DISTINCT
    p.POST_ID,
    t.TAG_NORMALIZED AS HASHTAG,
    t.TAG            AS HASHTAG_RAW,
    p.PUBLISHED_WEEK,
    p.VIEWS, p.ENGAGEMENTS, p.ENGAGEMENT_RATE
FROM SOCIAL_DE_DEMO.TIKTOK.STG_TIKTOK_POSTS p
JOIN MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.CONTENT_TAG cg ON cg.OBJECT_ID = p.POST_ID
JOIN MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.TAGS t ON t.TAG_ID = cg.TAG_ID
WHERE t.TAG_NORMALIZED IS NOT NULL
  -- DATA QUALITY: enable in production. Caption fragments leak into upstream tag
  -- tables and surface downstream as improbably high-lift edges.
  -- AND t.TAG_NORMALIZED NOT LIKE '% %'
  -- AND LENGTH(t.TAG_NORMALIZED) BETWEEN 2 AND 40
  -- AND t.TAG_NORMALIZED RLIKE '^[a-z0-9_]+$'
;

-- Platform-agnostic variant. Used for comment inheritance in layer 11.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG_ALL
COMMENT = 'Platform-agnostic post-to-hashtag bridge. Parent grain for comment inheritance.'
AS
SELECT DISTINCT ci.OBJECT_ID AS POST_ID, ci.PLATFORM, t.TAG_NORMALIZED AS HASHTAG
FROM MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.CONTENT_ITEMS ci
JOIN MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.CONTENT_TAG cg ON cg.OBJECT_ID = ci.OBJECT_ID
JOIN MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.TAGS t ON t.TAG_ID = cg.TAG_ID
WHERE t.TAG_NORMALIZED IS NOT NULL;
