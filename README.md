# Making Social Data Approachable: A Layered Strategy for Hashtag Clusters and Relationships

A reference data engineering pattern for turning a flat pile of social posts into an
organized, navigable structure — using hashtag co-occurrence graphs and vector embeddings
in Snowflake.

Every query here runs on licensed Socialgist TikTok data. Nothing is pseudocode.

---

## The problem this solves

Analysts open a social dataset and face tens of thousands of posts and thousands of
distinct hashtags. There is no obvious entry point. The usual response is to sort by
volume and look at the top 20 tags, which produces the same answer every time and misses
the interesting structure entirely.

The fix is not a better dashboard. It is a modeling change: stop treating hashtags as a
text attribute of a post, and start treating them as **nodes in a graph** and **points in
a vector space**. Both representations are cheap to build in SQL, and each one shows
something the other cannot.

---

## Strategy in one page

| Stage | Question it answers | Technique |
|---|---|---|
| 1. Conform | What is one row? | Post-grain staging |
| 2. Explode | Which tags are on which posts? | Bridge table at (post, hashtag) grain |
| 3. Count | Which tags matter by volume and reach? | Node stats |
| 4. Relate | Which tags travel together? | Self-join co-occurrence, Jaccard / lift / PMI |
| 5. Group | What are the observed communities? | Label propagation in SQL |
| 6. Judge | Which tags correlate with performance? | Lift vs corpus baseline |
| 7. Contextualize | What does this tag *mean*? | Build a context document per tag |
| 8. Embed | Where does it sit semantically? | `AI_EMBED`, materialized |
| 9. Relate again | Which tags mean the same thing? | `VECTOR_COSINE_SIMILARITY` |
| 10. Theme | What are the latent themes? | Nearest-seed assignment |

Stages 1–6 are the **observed** graph: what creators actually did.
Stages 7–10 are the **latent** space: what the language means.
The gap between them is where the insight lives.

---

## The two non-obvious decisions

Most of the value in this pipeline comes from two choices that are easy to get wrong.

### 1. Explode hashtags into their own grain before anything else

Relationship mapping is impossible while hashtags live inside a caption string or a
delimited column. The bridge table at `(post_id, hashtag)` grain is what makes the
co-occurrence self-join possible, and it is the single highest-leverage step in the
pipeline. Everything downstream is a consequence of it.

### 2. Embed the hashtag *with context*, never the bare token

This is the step teams skip, and skipping it is why embedding projects on social data
underperform.

`AI_EMBED('...', 'fyp')` is close to meaningless. The token carries no semantics on its
own, so the vector is noise and the resulting clusters look arbitrary.

Instead, synthesize a context document per hashtag — its top co-occurring neighbors plus a
sample of the captions it appears in — and embed *that*:

```
Hashtag: #fyp. Frequently used with: coffeetiktok, starbucks, barista, dunkin,
secretmenu. Example captions: trying the viral starbucks order everyone...
```

Now the vector encodes how the tag is actually used. This is the difference between
clusters an analyst trusts and clusters they quietly ignore. See
`sql/07_context_documents.sql`.

---

## Why you need both representations

Co-occurrence and embeddings answer different questions, and running only one leaves
signal on the table.

**Co-occurrence finds redundancy.** In the reference data, `dunkin`, `dunkindonuts`, and
`barista` sit at Jaccard 1.0 — they co-occur perfectly. That is not a discovery about the
category; it is one creator's fixed tag block. Three tags doing one tag's work. The metric
exposes it immediately.

**Embeddings find latent relationships.** These pairs are semantically near-identical and
**never once appeared on the same post** — completely invisible to graph analysis:

| Hashtag A | Hashtag B | Semantic similarity | Co-occurrences |
|---|---|---|---|
| `starbucksorder` | `starbuckssecretmenu` | 0.857 | 0 |
| `mycoffeeorder` | `starbucksorder` | 0.847 | 0 |
| `starbuckshack` | `starbuckssecretmenu` | 0.797 | 0 |
| `starbucksbarista` | `starbuckscoffee` | 0.789 | 0 |
| `coffee milk` | `milk of choice` | 0.813 | 0 |

This is the actionable output. Audiences discussing the same thing under
non-overlapping vocabulary are separate communities that no co-occurrence graph will ever
connect. For a brand, that is a content gap and a targeting opportunity in one row.

The `RELATIONSHIP_TYPE` column in `sql/09_semantic_edges.sql` labels every pair `OBSERVED`
or `LATENT` so an analyst can filter straight to the non-obvious set.

---

## Volume and performance are decoupled

Organizing by cluster is only useful if you also attach performance. In the reference
data, `secretmenu` carries the topical premise of the whole category but runs at **0.22×
baseline views**, while `starbuckscoffee` hits **6.2×**. The tags people use most are not
the tags that travel.

`sql/06_performance_lift.sql` computes this as a ratio against the corpus mean, so a tag's
lift is legible without any external benchmark.

---

## Resulting structure

Six semantic themes over the reference corpus, from ~576 raw hashtags:

| Theme | Tags | Posts | Avg fit | Character |
|---|---|---|---|---|
| `fyp` | 27 | 76 | 0.652 | Generic reach tags + broad food discovery |
| `starbucksdrinks` | 12 | 48 | 0.744 | Competitor set: 7brew, dutchbros, matcha |
| `starbucks` | 13 | 41 | 0.799 | Brand core + order/secret-menu language |
| `dunkin` | 7 | 31 | 0.811 | Dunkin + build-spec fragments |
| `barista` | 5 | 23 | 0.836 | Preparation / behind-counter POV |
| `coffeetiktok` | 4 | 21 | 0.865 | Community / category identity |

An analyst now has six doors instead of 576. Note the `fyp` theme has the weakest average
fit (0.652) — correctly so. It is a grab-bag of reach tags with no shared meaning, and low
average fit is the signal that tells you to split or discard a cluster rather than trust it.
`FIT_FLAG = 'WEAK_FIT_REVIEW'` surfaces individual tags below 0.55.

---

## Traps to design around

**Fan-out.** The bridge table multiplies rows. A post with 7 hashtags and 40 comments
becomes 280 rows. Any `SUM(likes)` off that grain is inflated 7×. Aggregate at post or
comment grain first, then join to the tag dimension, or use `COUNT(DISTINCT ...)`.

**Comments do not carry their own hashtags.** They inherit from the **root** post, not the
immediate parent — on a nested reply, the parent is another comment with no tags. Use
`COALESCE(root_object_id, parent_object_id)`. Keep an explicit
`TAG_ATTRIBUTION = 'inherited_from_post'` column so nobody mistakes an inherited tag for a
declared one. An inherited tag means the comment appeared *under* a post carrying that tag,
not that the commenter discussed it. See `sql/11_comment_inheritance.sql`.

**Dirty tags masquerade as strong signal.** The reference run surfaced
`medium shot of espresso` and `all done!!` as hashtags — caption fragments that leaked
into the upstream tag table. They appear as improbably high-lift edges. Co-occurrence is a
useful data quality detector; filter on length, whitespace, and character class at the
bridge layer before this reaches production.

**Materialize your embeddings.** `AI_EMBED` is a model call. Persist vectors in a table
with an `EMBEDDED_AT` timestamp and refresh incrementally. Never compute them inline in a
dashboard query.

**Cosine similarity is quadratic.** The full pairwise join is fine at a few thousand tags
and is not fine at a hundred thousand. Filter to tags above a minimum post count first —
the long tail is noise anyway — or use Cortex Search for approximate nearest neighbors at
scale.

---

## Run order

```
sql/01_staging.sql              -- post grain
sql/02_post_hashtag_bridge.sql  -- the pivotal step
sql/03_hashtag_stats.sql        -- nodes
sql/04_cooccurrence_edges.sql   -- observed edges
sql/05_graph_clusters.sql       -- observed communities
sql/06_performance_lift.sql     -- business answer
sql/07_context_documents.sql    -- context before embedding
sql/08_embeddings.sql           -- materialized vectors
sql/09_semantic_edges.sql       -- latent edges
sql/10_semantic_clusters.sql    -- themes
sql/11_comment_inheritance.sql  -- comment join pattern
sql/12_analyst_queries.sql      -- entry-point queries
```

Adapt the source references in `01` and `02` to your own tables. Layers 3 onward are
source-agnostic and need no changes.

---

## Adapting to your own data

The pipeline assumes only two things: a post-grain table with an ID and engagement
metrics, and a way to get one row per (post, hashtag). If hashtags arrive as a delimited
string or JSON array rather than a normalized bridge table, replace layer 2 with a
`LATERAL FLATTEN` or `SPLIT_TO_TABLE` and the rest of the stack is unchanged.

Reference implementation runs on 229 TikTok posts / 576 hashtags / 748 pairs. Metrics at
that volume are directional; the pipeline shape is what transfers.
