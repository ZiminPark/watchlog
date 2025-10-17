-- Example Queries for Scoring System
-- These queries demonstrate common operations with the scoring database

-- ==========================================
-- BASIC ENTITY AND ATTRIBUTE MANAGEMENT
-- ==========================================

-- 1. Insert a new company entity
INSERT INTO entities (entity_type_id, name, description, metadata)
VALUES (
    1, -- company type
    'Innovatech Solutions',
    'AI and machine learning solutions provider',
    JSON_OBJECT(
        'industry', 'Technology',
        'size', 'medium',
        'location', 'Seoul',
        'founded_year', 2018,
        'employee_count', 150
    )
);

-- 2. Add attributes for scoring
INSERT INTO entity_attributes (entity_id, criteria_id, value_numeric, value_text, source)
SELECT
    e.id,
    c.id,
    CASE c.name
        WHEN 'distance_km' THEN 25.5
        WHEN 'industry_match' THEN 0.95
        WHEN 'revenue_score' THEN 0.78
        WHEN 'years_in_business' THEN 6
        WHEN 'project_count' THEN 45
        WHEN 'success_rate' THEN 92.5
        ELSE NULL
    END,
    CASE c.name
        WHEN 'same_region' THEN 'Seoul'
        ELSE NULL
    END,
    'manual'
FROM entities e
CROSS JOIN scoring_criteria c
WHERE e.name = 'Innovatech Solutions'
AND c.is_active = TRUE
AND c.name IN ('distance_km', 'same_region', 'industry_match', 'revenue_score', 'years_in_business', 'project_count', 'success_rate');

-- 3. Update entity attributes
UPDATE entity_attributes
SET value_numeric = 0.82, last_updated = NOW()
WHERE entity_id = (SELECT id FROM entities WHERE name = 'Innovatech Solutions')
AND criteria_id = (SELECT id FROM scoring_criteria WHERE name = 'revenue_score');

-- ==========================================
-- SCORE COMPUTATION
-- ==========================================

-- 4. Calculate score for a specific entity pair
CALL CalculateScore(
    (SELECT id FROM entities WHERE name = 'Innovatech Solutions'),
    (SELECT id FROM entities WHERE name = 'AI Development Project'),
    (SELECT id FROM scoring_algorithms WHERE name = 'partner_match_v1')
);

-- 5. Batch calculate scores for multiple entity pairs
INSERT INTO score_computations (job_type, entity_a_id, entity_b_id, algorithm_id, priority)
SELECT
    'batch',
    c.id,
    o.id,
    (SELECT id FROM scoring_algorithms WHERE name = 'partner_match_v1'),
    100
FROM entities c
CROSS JOIN entities o
WHERE c.entity_type_id = 1 -- companies
AND o.entity_type_id = 2 -- opportunities
AND c.name = 'Innovatech Solutions';

-- 6. Check computation queue status
SELECT
    job_type,
    status,
    COUNT(*) as count,
    AVG(priority) as avg_priority
FROM score_computations
GROUP BY job_type, status
ORDER BY status, job_type;

-- ==========================================
-- QUERYING SCORES
-- ==========================================

-- 7. Get latest scores for all entity pairs
SELECT
    ls.algorithm_name,
    ls.entity_a_name,
    ls.entity_b_name,
    ls.score_value,
    ls.score_normalized,
    ls.confidence,
    ls.computed_at
FROM latest_scores ls
ORDER BY ls.score_normalized DESC;

-- 8. Get top scoring matches for a specific company
SELECT
    eb.name as opportunity_name,
    s.score_normalized,
    s.confidence,
    s.computed_at,
    sa.name as algorithm_used
FROM scores s
JOIN entities ea ON s.entity_a_id = ea.id
JOIN entities eb ON s.entity_b_id = eb.id
JOIN scoring_algorithms sa ON s.algorithm_id = sa.id
WHERE ea.name = 'Innovatech Solutions'
AND s.status = 'completed'
AND s.computed_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)
ORDER BY s.score_normalized DESC
LIMIT 10;

-- 9. Get score breakdown by criteria for a specific score
SELECT
    sc.criteria_id,
    scr.display_name as criteria_name,
    sc.raw_value,
    sc.transformed_value,
    sc.weighted_value,
    sc.contribution,
    sc.confidence
FROM score_components sc
JOIN scoring_criteria scr ON sc.criteria_id = scr.id
JOIN scores s ON sc.score_id = s.id
WHERE s.id = (
    SELECT s2.id FROM scores s2
    JOIN entities ea ON s2.entity_a_id = ea.id
    WHERE ea.name = 'Innovatech Solutions'
    ORDER BY s2.computed_at DESC
    LIMIT 1
);

-- 10. Track score changes over time
SELECT
    st.changed_at,
    st.previous_score,
    st.new_score,
    st.score_change,
    st.percentage_change,
    st.change_reason
FROM score_trends st
JOIN scores s ON st.score_id = s.id
JOIN entities ea ON s.entity_a_id = ea.id
WHERE ea.name = 'Innovatech Solutions'
ORDER BY st.changed_at DESC
LIMIT 20;

-- ==========================================
-- ANALYTICS AND REPORTING
-- ==========================================

-- 11. Average scores by algorithm
SELECT
    sa.name as algorithm_name,
    COUNT(*) as score_count,
    AVG(s.score_normalized) as avg_normalized_score,
    MIN(s.score_normalized) as min_score,
    MAX(s.score_normalized) as max_score,
    AVG(s.confidence) as avg_confidence
FROM scores s
JOIN scoring_algorithms sa ON s.algorithm_id = sa.id
WHERE s.status = 'completed'
AND s.computed_at >= DATE_SUB(NOW(), INTERVAL 30 DAY)
GROUP BY sa.name
ORDER BY avg_normalized_score DESC;

-- 12. Score distribution by criteria category
SELECT
    cc.name as category_name,
    COUNT(sc.id) as component_count,
    AVG(sc.contribution) as avg_contribution,
    SUM(sc.weighted_value) as total_weighted_value
FROM score_components sc
JOIN scoring_criteria scr ON sc.criteria_id = scr.id
JOIN criteria_categories cc ON scr.category_id = cc.id
JOIN scores s ON sc.score_id = s.id
WHERE s.status = 'completed'
AND s.computed_at >= DATE_SUB(NOW(), INTERVAL 30 DAY)
GROUP BY cc.name
ORDER BY avg_contribution DESC;

-- 13. Entity performance analysis
SELECT
    e.name as entity_name,
    e.entity_type_id,
    COUNT(s.id) as times_scored,
    AVG(s.score_normalized) as avg_score,
    COUNT(CASE WHEN s.score_normalized > 0.7 THEN 1 END) as high_score_count,
    MAX(s.computed_at) as last_scored
FROM entities e
LEFT JOIN scores s ON e.id IN (s.entity_a_id, s.entity_b_id)
WHERE e.is_active = TRUE
GROUP BY e.id, e.name, e.entity_type_id
HAVING times_scored > 0
ORDER BY avg_score DESC;

-- 14. Scoring algorithm performance metrics
SELECT
    sm.algorithm_id,
    sa.name as algorithm_name,
    sm.metric_date,
    sm.computation_count,
    sm.avg_computation_time_ms,
    sm.success_rate,
    ROUND(sm.success_rate * 100, 2) as success_rate_percent
FROM scoring_metrics sm
JOIN scoring_algorithms sa ON sm.algorithm_id = sa.id
WHERE sm.metric_date >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
ORDER BY sm.metric_date DESC, sm.algorithm_id;

-- ==========================================
-- DATA MAINTENANCE
-- ==========================================

-- 15. Clean up expired scores
DELETE FROM scores
WHERE expires_at < NOW()
AND status != 'computing';

-- 16. Update outdated scores
UPDATE scores
SET status = 'outdated'
WHERE computed_at < DATE_SUB(NOW(), INTERVAL 7 DAY)
AND status = 'completed';

-- 17. Archive old score history
DELETE FROM score_history
WHERE changed_at < DATE_SUB(NOW(), INTERVAL 90 DAY);

-- 18. Find entities without recent attributes
SELECT
    e.name as entity_name,
    e.entity_type_id,
    MAX(ea.last_updated) as last_attribute_update,
    DATEDIFF(NOW(), MAX(ea.last_updated)) as days_since_update
FROM entities e
LEFT JOIN entity_attributes ea ON e.id = ea.entity_id
WHERE e.is_active = TRUE
GROUP BY e.id, e.name, e.entity_type_id
HAVING days_since_update > 30 OR last_attribute_update IS NULL
ORDER BY days_since_update DESC;

-- ==========================================
-- ADVANCED QUERIES
-- ==========================================

-- 19. Find best matches for multiple criteria
SELECT
    eb.name as opportunity_name,
    s.score_normalized,
    JSON_EXTRACT(ea.metadata, '$.industry') as company_industry,
    JSON_EXTRACT(eb.metadata, '$.sector') as opportunity_sector,
    AVG(CASE
        WHEN scr.name IN ('industry_match', 'sector_compatibility') THEN sc.contribution
        ELSE NULL
    END) as industry_score_contribution
FROM scores s
JOIN entities ea ON s.entity_a_id = ea.id
JOIN entities eb ON s.entity_b_id = eb.id
LEFT JOIN score_components sc ON s.id = sc.score_id
LEFT JOIN scoring_criteria scr ON sc.criteria_id = scr.id
WHERE ea.entity_type_id = 1 -- companies
AND eb.entity_type_id = 2 -- opportunities
AND s.status = 'completed'
AND s.score_normalized > 0.6
GROUP BY s.id, eb.name, s.score_normalized, ea.metadata, eb.metadata
HAVING industry_score_contribution > 0.2
ORDER BY s.score_normalized DESC, industry_score_contribution DESC;

-- 20. Correlation between criteria and final scores
SELECT
    scr.name as criteria_name,
    cc.name as category_name,
    COUNT(sc.id) as sample_size,
    CORR(sc.transformed_value, s.score_value) as correlation_with_score,
    AVG(sc.contribution) as avg_contribution_to_score
FROM score_components sc
JOIN scoring_criteria scr ON sc.criteria_id = scr.id
JOIN criteria_categories cc ON scr.category_id = cc.id
JOIN scores s ON sc.score_id = s.id
WHERE s.status = 'completed'
AND s.computed_at >= DATE_SUB(NOW(), INTERVAL 90 DAY)
AND sc.transformed_value IS NOT NULL
GROUP BY scr.id, scr.name, cc.name
HAVING sample_size >= 10
ORDER BY ABS(correlation_with_score) DESC;

-- 21. Score prediction based on attribute patterns
SELECT
    e.name as entity_name,
    AVG(ea.value_numeric) as avg_numeric_attributes,
    COUNT(ea.id) as attribute_count,
    COUNT(s.id) as score_count,
    AVG(s.score_normalized) as predicted_score_range
FROM entities e
LEFT JOIN entity_attributes ea ON e.id = ea.entity_id
LEFT JOIN scores s ON e.id IN (s.entity_a_id, s.entity_b_id)
WHERE e.is_active = TRUE
AND e.entity_type_id = 1 -- companies
GROUP BY e.id, e.name
ORDER BY predicted_score_range DESC;

-- 22. Identify scoring anomalies
SELECT
    s.id as score_id,
    ea.name as entity_a_name,
    eb.name as entity_b_name,
    s.score_value,
    s.confidence,
    COUNT(sc.id) as component_count,
    SUM(sc.contribution) as total_contribution,
    (s.score_value - COALESCE(SUM(sc.contribution), 0)) as calculation_variance
FROM scores s
JOIN entities ea ON s.entity_a_id = ea.id
LEFT JOIN entities eb ON s.entity_b_id = eb.id
LEFT JOIN score_components sc ON s.id = sc.score_id
WHERE s.status = 'completed'
AND s.computed_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)
GROUP BY s.id, ea.name, eb.name, s.score_value, s.confidence
HAVING ABS(calculation_variance) > 0.01 -- Significant calculation variance
ORDER BY ABS(calculation_variance) DESC;

-- ==========================================
-- PERFORMANCE MONITORING
-- ==========================================

-- 23. Database performance metrics
SELECT
    TABLE_NAME,
    TABLE_ROWS,
    DATA_LENGTH / 1024 / 1024 as data_mb,
    INDEX_LENGTH / 1024 / 1024 as index_mb,
    (DATA_LENGTH + INDEX_LENGTH) / 1024 / 1024 as total_mb
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = DATABASE()
AND TABLE_NAME LIKE 'score_%'
ORDER BY total_mb DESC;

-- 24. Query performance analysis
SELECT
    'entity_attributes' as table_name,
    COUNT(*) as row_count,
    COUNT(DISTINCT entity_id) as unique_entities,
    COUNT(DISTINCT criteria_id) as unique_criteria,
    AVG(confidence) as avg_confidence
FROM entity_attributes
UNION ALL
SELECT
    'scores' as table_name,
    COUNT(*) as row_count,
    COUNT(DISTINCT CONCAT(entity_a_id, '-', COALESCE(entity_b_id, 0))) as unique_pairs,
    COUNT(DISTINCT algorithm_id) as unique_algorithms,
    AVG(confidence) as avg_confidence
FROM scores
WHERE status = 'completed';

-- 25. Score computation timing analysis
SELECT
    sc.status,
    COUNT(*) as job_count,
    AVG(TIMESTAMPDIFF(MINUTE, scheduled_at, COALESCE(completed_at, NOW()))) as avg_minutes,
    MIN(TIMESTAMPDIFF(MINUTE, scheduled_at, COALESCE(completed_at, NOW()))) as min_minutes,
    MAX(TIMESTAMPDIFF(MINUTE, scheduled_at, COALESCE(completed_at, NOW()))) as max_minutes
FROM score_computations sc
WHERE sc.scheduled_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)
GROUP BY sc.status
ORDER BY job_count DESC;

-- ==========================================
-- DATA EXPORT AND REPORTING
-- ==========================================

-- 26. Export scores for external analysis
SELECT
    ea.name as company_name,
    eb.name as opportunity_name,
    sa.name as algorithm_name,
    s.score_value,
    s.score_normalized,
    s.confidence,
    s.computed_at,
    JSON_OBJECT(
        'company_metadata', ea.metadata,
        'opportunity_metadata', eb.metadata,
        'score_metadata', s.metadata
    ) as full_metadata
FROM scores s
JOIN entities ea ON s.entity_a_id = ea.id
JOIN entities eb ON s.entity_b_id = eb.id
JOIN scoring_algorithms sa ON s.algorithm_id = sa.id
WHERE s.status = 'completed'
AND s.computed_at >= DATE_SUB(NOW(), INTERVAL 30 DAY)
ORDER BY s.score_normalized DESC;

-- 27. Generate scoring report summary
SELECT
    'SCORING SYSTEM REPORT' as report_title,
    NOW() as report_date,
    (
        SELECT COUNT(*) FROM entities WHERE is_active = TRUE
    ) as total_active_entities,
    (
        SELECT COUNT(*) FROM scores WHERE status = 'completed'
        AND computed_at >= DATE_SUB(NOW(), INTERVAL 24 HOUR)
    ) as scores_last_24h,
    (
        SELECT AVG(score_normalized) FROM scores
        WHERE status = 'completed'
        AND computed_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)
    ) as avg_score_last_7d,
    (
        SELECT COUNT(*) FROM score_computations
        WHERE status IN ('queued', 'running')
    ) as pending_computations;

-- 28. Entity scoring readiness assessment
SELECT
    e.name as entity_name,
    e.entity_type_id,
    COUNT(ea.id) as attribute_count,
    COUNT(DISTINCT ea.criteria_id) as unique_criteria_count,
    COUNT(scr.id) as total_active_criteria,
    ROUND(
        COUNT(DISTINCT ea.criteria_id) / COUNT(scr.id) * 100, 2
    ) as readiness_percentage,
    CASE
        WHEN COUNT(DISTINCT ea.criteria_id) >= COUNT(scr.id) * 0.8 THEN 'Ready'
        WHEN COUNT(DISTINCT ea.criteria_id) >= COUNT(scr.id) * 0.5 THEN 'Partially Ready'
        ELSE 'Needs More Data'
    END as readiness_status
FROM entities e
CROSS JOIN (SELECT COUNT(*) as id FROM scoring_criteria WHERE is_active = TRUE) scr
LEFT JOIN entity_attributes ea ON e.id = ea.entity_id
WHERE e.is_active = TRUE
GROUP BY e.id, e.name, e.entity_type_id, scr.id
ORDER BY readiness_percentage DESC;