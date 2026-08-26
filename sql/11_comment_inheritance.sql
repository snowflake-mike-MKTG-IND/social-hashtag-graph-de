-- Layer 11: joining comments to hashtags.
--
-- Comments do not carry hashtags of their own. Verified across the reference
-- dataset: zero of 1,154 comments had any tag rows. So the join is an inheritance,
-- and the field you inherit on matters.
--
-- Use the ROOT post, not the immediate parent. On a nested reply the parent is
-- another comment, which has no tags, and the join silently returns nothing.
-- COALESCE handles depth-1 replies where root may be null.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.STG_COMMENTS
COMMENT = 'Comment grain. Comments resolve to the ROOT post, not the immediate parent.'
AS
SELECT
    ci.OBJECT_ID                                     AS COMMENT_ID,
    COALESCE(ci.ROOT_OBJECT_ID, ci.PARENT_OBJECT_ID) AS POST_ID,
    ci.PARENT_OBJECT_ID,
    CASE WHEN ci.PARENT_OBJECT_ID = ci.ROOT_OBJECT_ID THEN 1 ELSE 2 END AS REPLY_DEPTH,
    ci.PLATFORM, ci.AUTHOR_ID, ci.PUBLISHED_AT,
    ct.TEXT_VALUE                                    AS COMMENT_TEXT
FROM MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.CONTENT_ITEMS ci
LEFT JOIN MENU_HACKING_TREND_INTELLIGENCE.MENU_HACKING.CONTENT_TEXT ct
       ON ct.OBJECT_ID = ci.OBJECT_ID AND ct.TEXT_TYPE = 'body'
WHERE ci.ENTITY_TYPE = 'comment';

-- FAN-OUT WARNING: grain here is (comment, hashtag). A post with 7 hashtags and
-- 40 comments becomes 280 rows. Any SUM() of engagement off this view is inflated
-- 7x. Aggregate at comment grain first, then join to the tag dimension, or use
-- COUNT(DISTINCT COMMENT_ID).
--
-- TAG_ATTRIBUTION is deliberately explicit. An inherited tag means the comment
-- appeared UNDER a post carrying that tag. It does not mean the commenter
-- discussed it. Keeping the column stops downstream consumers from mistaking an
-- inherited tag for a declared one.
CREATE OR REPLACE VIEW SOCIAL_DE_DEMO.TIKTOK.COMMENT_HASHTAG
COMMENT = 'Layer 11 - comments inherit hashtags from their ROOT post. Fan-out: grain is (comment, hashtag).'
AS
SELECT c.COMMENT_ID, c.POST_ID, c.REPLY_DEPTH, c.PLATFORM, ph.HASHTAG,
       'inherited_from_post' AS TAG_ATTRIBUTION, c.COMMENT_TEXT
FROM SOCIAL_DE_DEMO.TIKTOK.STG_COMMENTS c
JOIN SOCIAL_DE_DEMO.TIKTOK.POST_HASHTAG_ALL ph ON ph.POST_ID = c.POST_ID;

-- Correct de-fanned aggregation: comment volume per hashtag.
-- SELECT HASHTAG, COUNT(DISTINCT COMMENT_ID) AS COMMENT_CT
-- FROM SOCIAL_DE_DEMO.TIKTOK.COMMENT_HASHTAG GROUP BY 1 ORDER BY 2 DESC;
