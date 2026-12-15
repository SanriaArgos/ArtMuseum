SET search_path TO art_museum, public;

-- 1. Проверка перед выставкой
CREATE OR REPLACE PROCEDURE art_museum.check_exhibition(p_art_id int)
LANGUAGE plpgsql AS $$
DECLARE
    a RECORD;
BEGIN
    SELECT * INTO a FROM art_museum.arts WHERE art_id = p_art_id;
    
	IF NOT FOUND THEN
        RAISE NOTICE 'Произведение не найдено';
    
	ELSIF EXISTS (SELECT 1 FROM art_museum.exhibition_arts ea
                  JOIN art_museum.exhibitions e ON e.exhibition_id = ea.exhibition_id
                  WHERE ea.art_id = p_art_id AND CURRENT_DATE BETWEEN e.start_date AND e.end_date) THEN
        RAISE NOTICE 'Произведение уже находится на выставке';
    
	ELSIF COALESCE(a.last_restoration_date, a.acquisition_date) + a.restoration_interval_months * INTERVAL '1 month' <= CURRENT_DATE
          OR EXISTS (SELECT 1 FROM art_museum.restorations WHERE art_id = p_art_id AND status = 'in_progress') THEN
        RAISE NOTICE 'Произведение требует реставрации или уже реставрируется';
    
	ELSIF a.transport_allowed = FALSE THEN
        RAISE NOTICE 'Транспортировка произведения запрещена';
    
	ELSE
        RAISE NOTICE 'Можно выставить';
    
	END IF;
END;
$$;

CALL art_museum.check_exhibition(1);
CALL art_museum.check_exhibition(2);
CALL art_museum.check_exhibition(3);
CALL art_museum.check_exhibition(4);


-- План реставраций
SET search_path TO art_museum, public;

CREATE OR REPLACE PROCEDURE plan_restorations()
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO restorations(art_id, planned_date, status)
    SELECT candidates.art_id,
           GREATEST(candidates.next_restoration_date, CURRENT_DATE + (candidates.queue_position - 1) * 7),
           'planned'
    FROM (
        SELECT a.art_id,
               (COALESCE(a.last_restoration_date, a.acquisition_date) + a.restoration_interval_months * INTERVAL '1 month')::date AS next_restoration_date,
               ROW_NUMBER() OVER (
                   ORDER BY (10 - a.condition_score) * 2
                          + a.value_score
                          + (SELECT COUNT(*) FROM exhibition_arts ea
                             WHERE ea.art_id = a.art_id) DESC
               )::int AS queue_position
        FROM arts a	
        WHERE (COALESCE(a.last_restoration_date, a.acquisition_date) + a.restoration_interval_months * INTERVAL '1 month')::date <= CURRENT_DATE + 365
          AND NOT EXISTS (SELECT 1 FROM restorations r WHERE r.art_id = a.art_id AND r.status IN ('planned', 'in_progress'))
	) candidates;
END;
$$;

CALL plan_restorations();

SELECT a.title,
       a.condition_score,
       a.value_score,
       (SELECT COUNT(*) FROM exhibition_arts ea WHERE ea.art_id = a.art_id) AS exhibitions_count,
       r.planned_date
FROM restorations r
JOIN arts a ON a.art_id = r.art_id
WHERE r.status = 'planned'
ORDER BY r.planned_date;
