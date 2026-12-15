SET search_path TO art_museum, public;

-- 1
CREATE OR REPLACE VIEW art_museum.v_exhibition_popularity AS
SELECT e.exhibition_id,
       e.name,
       e.start_date,
       e.end_date,
       COUNT(DISTINCT t.visitor_id)                                  AS visitors,
       COUNT(ev.visit_id)                                            AS visits,
       ROUND(AVG(EXTRACT(EPOCH FROM (ev.exit_time - ev.entry_time)) / 60)::numeric, 1)
                                                                     AS avg_stay_minutes,
       ROUND(AVG(r.rating), 2)                                       AS avg_rating,
       COUNT(r.review_id)                                            AS reviews
FROM exhibitions e
LEFT JOIN exhibition_visits  ev ON ev.exhibition_id = e.exhibition_id
LEFT JOIN tickets            t  ON t.ticket_id = ev.ticket_id
LEFT JOIN exhibition_reviews r  ON r.visit_id = ev.visit_id
WHERE e.end_date < CURRENT_DATE
GROUP BY e.exhibition_id, e.name, e.start_date, e.end_date
ORDER BY visitors DESC, avg_rating DESC NULLS LAST;

SELECT * FROM art_museum.v_exhibition_popularity
ORDER BY visitors DESC, avg_rating DESC NULLS LAST;

-- 2
CREATE OR REPLACE VIEW art_museum.v_collection_movements AS
SELECT a.art_id,
       a.title,
       COALESCE(m.moves, 0)                         AS hall_moves,
       m.last_move,
       COALESCE(x.exhibitions, 0)                   AS exhibitions_count,
       COALESCE(m.moves, 0) + COALESCE(x.exhibitions, 0) AS total_activity
FROM arts a
LEFT JOIN (
    SELECT art_id, COUNT(*) AS moves, MAX(movement_date) AS last_move
    FROM art_movements
    WHERE movement_date <= CURRENT_TIMESTAMP
    GROUP BY art_id
) m ON m.art_id = a.art_id
LEFT JOIN (
    SELECT ea.art_id, COUNT(*) AS exhibitions
    FROM exhibition_arts ea
    JOIN exhibitions e ON e.exhibition_id = ea.exhibition_id
    WHERE e.start_date <= CURRENT_DATE
    GROUP BY ea.art_id
) x ON x.art_id = a.art_id
ORDER BY total_activity DESC, a.title;

SELECT * FROM art_museum.v_collection_movements
ORDER BY total_activity DESC, title;
