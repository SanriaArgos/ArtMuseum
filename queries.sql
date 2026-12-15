SET search_path TO art_museum, public;

-- 1
SELECT h.hall_number, s.name AS style, COUNT(a.art_id) AS arts_count
FROM halls h
JOIN arts a ON a.hall_id = h.hall_id
JOIN arts_styles ast ON ast.art_id = a.art_id
JOIN styles s ON s.style_id = ast.style_id
GROUP BY h.hall_number, s.style_id, s.name
HAVING COUNT(a.art_id) > 10
ORDER BY h.hall_number, arts_count DESC;

-- 2
SELECT ar.full_name, COUNT(aa.art_id) AS arts_count
FROM artists ar
JOIN arts_artists aa ON aa.artist_id = ar.artist_id
WHERE NOT EXISTS (
    SELECT ea.art_id
    FROM arts_artists aa1
    JOIN exhibition_arts ea ON ea.art_id = aa1.art_id
    JOIN exhibitions e ON e.exhibition_id = ea.exhibition_id
    WHERE aa1.artist_id = ar.artist_id
    AND e.end_date >= CURRENT_DATE - INTERVAL '2 years'
    AND e.start_date <= CURRENT_DATE
)
GROUP BY ar.artist_id, ar.full_name
ORDER BY ar.full_name;

-- 3
WITH daily_visits AS (
    SELECT visit_date, COUNT(DISTINCT visitor_id) FILTER (WHERE entry_time IS NOT NULL) AS visitors_count
    FROM tickets
    WHERE visit_date <= CURRENT_DATE
    GROUP BY visit_date
)
SELECT to_char(visit_date, 'Dy') AS day_of_week, ROUND(AVG(visitors_count), 2) AS avg_visitors
FROM daily_visits
GROUP BY to_char(visit_date, 'Dy')
ORDER BY avg_visitors DESC;

-- 4.
WITH restoration_dates AS (
    SELECT art_id, title, last_restoration_date,
           COALESCE(last_restoration_date, acquisition_date) + restoration_interval_months * INTERVAL '1 month' AS next_restoration_date
    FROM arts
)
SELECT r.title, ar.full_name, r.last_restoration_date
FROM restoration_dates r
JOIN arts_artists aa ON aa.art_id = r.art_id
JOIN artists ar ON ar.artist_id = aa.artist_id
WHERE r.next_restoration_date BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL '6 months'
ORDER BY r.next_restoration_date, r.title, ar.full_name;