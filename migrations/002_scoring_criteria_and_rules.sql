-- Migration 002: Scoring Criteria and Rules
-- Created: 2025-01-17
-- Description: Adds default scoring criteria and rules

-- Insert default scoring criteria
INSERT IGNORE INTO scoring_criteria (name, display_name, description, category_id, data_type, weight, min_value, max_value, unit) VALUES
-- Geographic criteria
('distance_km', 'Geographic Distance', 'Physical distance between entities in kilometers', 1, 'numeric', 0.8, 0, 20000, 'km'),
('same_region', 'Same Region', 'Whether entities are in the same administrative region', 1, 'boolean', 0.2, 0, 1, 'boolean'),

-- Industry criteria
('industry_match', 'Industry Alignment', 'How well industries align (0-1 scale)', 2, 'numeric', 0.7, 0, 1, 'score'),
('sector_compatibility', 'Sector Compatibility', 'Compatibility score between business sectors', 2, 'numeric', 0.3, 0, 1, 'score'),

-- Financial criteria
('revenue_score', 'Revenue Score', 'Normalized revenue score (0-1 scale)', 3, 'numeric', 0.4, 0, 1, 'score'),
('credit_rating', 'Credit Rating', 'Financial credit rating score', 3, 'categorical', 0.3, 0, 100, 'points'),
('financial_stability', 'Financial Stability', 'Overall financial stability score', 3, 'numeric', 0.3, 0, 1, 'score'),

-- Experience criteria
('years_in_business', 'Years in Business', 'Number of years the entity has been operating', 4, 'numeric', 0.4, 0, 100, 'years'),
('project_count', 'Project Count', 'Number of relevant projects completed', 4, 'numeric', 0.3, 0, 1000, 'count'),
('success_rate', 'Success Rate', 'Historical success rate percentage', 4, 'numeric', 0.3, 0, 100, 'percent'),

-- Cultural criteria
('values_alignment', 'Values Alignment', 'Alignment of organizational values and culture', 5, 'numeric', 0.6, 0, 1, 'score'),
('communication_style', 'Communication Style', 'Compatibility of communication approaches', 5, 'categorical', 0.4, 0, 1, 'score');

-- Scoring rules that define how criteria are calculated and weighted
INSERT IGNORE INTO scoring_rules (algorithm_id, criteria_id, rule_type, rule_config, priority) VALUES

-- Partner Match Algorithm Rules
(1, 1, 'transformation', '{"type": "inverse_distance", "max_distance": 20000, "decay_rate": 0.5}', 10), -- distance_km
(1, 2, 'transformation', '{"type": "boolean_boost", "boost_factor": 1.2}', 20), -- same_region
(1, 3, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 30), -- industry_match
(1, 4, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 40), -- sector_compatibility
(1, 5, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 50), -- revenue_score
(1, 6, 'transformation', '{"type": "categorical_mapping", "mapping": {"AAA": 1.0, "AA": 0.9, "A": 0.7, "BBB": 0.5, "BB": 0.3}}', 60), -- credit_rating
(1, 7, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 70), -- financial_stability
(1, 8, 'transformation', '{"type": "logarithmic_scale", "base": 2, "max_years": 100}', 80), -- years_in_business
(1, 9, 'transformation', '{"type": "square_root_scale", "max_projects": 1000}', 90), -- project_count
(1, 10, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 100), -- success_rate
(1, 11, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 110), -- values_alignment
(1, 12, 'transformation', '{"type": "categorical_mapping", "mapping": {"formal": 1.0, "semi_formal": 0.7, "casual": 0.4}}', 120), -- communication_style

-- Opportunity Scoring Algorithm Rules
(2, 3, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 10), -- industry_match
(2, 4, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 20), -- sector_compatibility
(2, 5, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 30), -- revenue_score
(2, 6, 'transformation', '{"type": "categorical_mapping", "mapping": {"AAA": 1.0, "AA": 0.9, "A": 0.7, "BBB": 0.5, "BB": 0.3}}', 40), -- credit_rating
(2, 7, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 50), -- financial_stability
(2, 8, 'transformation', '{"type": "logarithmic_scale", "base": 2, "max_years": 100}', 60), -- years_in_business
(2, 9, 'transformation', '{"type": "square_root_scale", "max_projects": 1000}', 70), -- project_count
(2, 10, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 80), -- success_rate
(2, 11, 'transformation', '{"type": "direct_scale", "scale_factor": 1.0}', 90), -- values_alignment
(2, 12, 'transformation', '{"type": "categorical_mapping", "mapping": {"formal": 1.0, "semi_formal": 0.7, "casual": 0.4}}', 100); -- communication_style

COMMIT;