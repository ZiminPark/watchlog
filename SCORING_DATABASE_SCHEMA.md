# MySQL Scoring Results Database Schema

## Overview

This document describes the MySQL database schema designed for storing scoring results in the Proact V2 business partner matching system. The schema supports flexible scoring algorithms, multiple entity types, and comprehensive tracking of score calculations and history.

## Architecture

The scoring system is designed around the following core concepts:

- **Entities**: Items that can be scored (companies, opportunities, users, locations)
- **Scoring Criteria**: Individual factors used in score calculations
- **Scoring Algorithms**: Different models for computing scores
- **Scores**: Computed results with metadata and history tracking
- **Score Components**: Breakdown of scores by individual criteria

## Schema Design

### Core Tables

#### 1. `entity_types`

Defines types of entities that can participate in scoring.

```sql
CREATE TABLE entity_types (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);
```

**Default Data:**
- `company` - Business/company entities
- `opportunity` - Business opportunities or projects
- `user` - Individual users
- `location` - Geographic locations/regions

#### 2. `criteria_categories`

Groups scoring criteria into logical categories.

```sql
CREATE TABLE criteria_categories (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    weight DECIMAL(5,4) DEFAULT 1.0000,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);
```

**Default Categories:**
- `geographic` - Location and proximity factors (25% default weight)
- `industry` - Industry alignment (30% default weight)
- `financial` - Financial indicators (20% default weight)
- `experience` - Past performance metrics (15% default weight)
- `cultural` - Organizational culture alignment (10% default weight)

#### 3. `scoring_algorithms`

Defines different scoring models and their configurations.

```sql
CREATE TABLE scoring_algorithms (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    version VARCHAR(20) NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    config JSON,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);
```

**Default Algorithms:**
- `partner_match_v1` - Partner matching for business opportunities
- `opportunity_scoring_v1` - Opportunity relevance scoring for companies

#### 4. `scoring_criteria`

Individual scoring factors with their properties.

```sql
CREATE TABLE scoring_criteria (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    display_name VARCHAR(200),
    description TEXT,
    category_id INT NOT NULL,
    data_type ENUM('numeric', 'categorical', 'boolean', 'text') NOT NULL,
    weight DECIMAL(5,4) DEFAULT 1.0000,
    min_value DECIMAL(10,4),
    max_value DECIMAL(10,4),
    unit VARCHAR(50),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES criteria_categories(id)
);
```

**Default Criteria:**

**Geographic:**
- `distance_km` - Physical distance in kilometers
- `same_region` - Same administrative region (boolean)

**Industry:**
- `industry_match` - Industry alignment score (0-1)
- `sector_compatibility` - Sector compatibility score (0-1)

**Financial:**
- `revenue_score` - Normalized revenue score (0-1)
- `credit_rating` - Credit rating points
- `financial_stability` - Financial stability score (0-1)

**Experience:**
- `years_in_business` - Years of operation
- `project_count` - Number of projects completed
- `success_rate` - Historical success rate percentage

**Cultural:**
- `values_alignment` - Organizational values alignment (0-1)
- `communication_style` - Communication approach compatibility

#### 5. `entities`

The entities being scored (companies, opportunities, etc.).

```sql
CREATE TABLE entities (
    id INT PRIMARY KEY AUTO_INCREMENT,
    entity_type_id INT NOT NULL,
    external_id VARCHAR(255),
    name VARCHAR(500) NOT NULL,
    description TEXT,
    metadata JSON,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (entity_type_id) REFERENCES entity_types(id)
);
```

#### 6. `entity_attributes`

Raw attribute values for entities used in scoring calculations.

```sql
CREATE TABLE entity_attributes (
    id INT PRIMARY KEY AUTO_INCREMENT,
    entity_id INT NOT NULL,
    criteria_id INT NOT NULL,
    value_numeric DECIMAL(15,6),
    value_text TEXT,
    value_boolean BOOLEAN,
    value_categorical VARCHAR(255),
    confidence DECIMAL(3,2) DEFAULT 1.00,
    source VARCHAR(100),
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (entity_id) REFERENCES entities(id),
    FOREIGN KEY (criteria_id) REFERENCES scoring_criteria(id),
    UNIQUE KEY unique_entity_criteria (entity_id, criteria_id)
);
```

#### 7. `scores`

Computed scores with metadata.

```sql
CREATE TABLE scores (
    id INT PRIMARY KEY AUTO_INCREMENT,
    entity_a_id INT NOT NULL,
    entity_b_id INT,
    algorithm_id INT NOT NULL,
    score_value DECIMAL(10,6) NOT NULL,
    score_normalized DECIMAL(5,4),
    confidence DECIMAL(3,2) DEFAULT 1.00,
    status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') DEFAULT 'pending',
    computed_at TIMESTAMP NULL,
    expires_at TIMESTAMP NULL,
    error_message TEXT,
    metadata JSON,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (entity_a_id) REFERENCES entities(id),
    FOREIGN KEY (entity_b_id) REFERENCES entities(id),
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id)
);
```

#### 8. `score_components`

Breakdown of scores by individual criteria.

```sql
CREATE TABLE score_components (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL,
    criteria_id INT NOT NULL,
    raw_value DECIMAL(15,6),
    transformed_value DECIMAL(15,6),
    weighted_value DECIMAL(15,6),
    contribution DECIMAL(10,6),
    confidence DECIMAL(3,2) DEFAULT 1.00,
    FOREIGN KEY (score_id) REFERENCES scores(id),
    FOREIGN KEY (criteria_id) REFERENCES scoring_criteria(id)
);
```

#### 9. `score_history`

Historical tracking of score changes.

```sql
CREATE TABLE score_history (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL,
    previous_score DECIMAL(10,6),
    new_score DECIMAL(10,6) NOT NULL,
    change_reason VARCHAR(255),
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    changed_by VARCHAR(100),
    algorithm_version VARCHAR(20),
    metadata JSON,
    FOREIGN KEY (score_id) REFERENCES scores(id)
);
```

### Supporting Tables

#### 10. `scoring_rules`

Defines how criteria are transformed and weighted for specific algorithms.

```sql
CREATE TABLE scoring_rules (
    id INT PRIMARY KEY AUTO_INCREMENT,
    algorithm_id INT NOT NULL,
    criteria_id INT NOT NULL,
    rule_type ENUM('transformation', 'weighting', 'filtering', 'normalization') NOT NULL,
    rule_config JSON NOT NULL,
    priority INT DEFAULT 100,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id),
    FOREIGN KEY (criteria_id) REFERENCES scoring_criteria(id),
    UNIQUE KEY unique_algorithm_criteria (algorithm_id, criteria_id)
);
```

#### 11. `score_computations`

Queue for score computation jobs.

```sql
CREATE TABLE score_computations (
    id INT PRIMARY KEY AUTO_INCREMENT,
    job_type ENUM('single', 'batch', 'refresh') NOT NULL,
    entity_a_id INT NOT NULL,
    entity_b_id INT,
    algorithm_id INT NOT NULL,
    priority INT DEFAULT 100,
    status ENUM('queued', 'running', 'completed', 'failed', 'cancelled') DEFAULT 'queued',
    scheduled_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    started_at TIMESTAMP NULL,
    completed_at TIMESTAMP NULL,
    error_message TEXT,
    progress_percentage INT DEFAULT 0,
    retry_count INT DEFAULT 0,
    max_retries INT DEFAULT 3,
    metadata JSON,
    FOREIGN KEY (entity_a_id) REFERENCES entities(id),
    FOREIGN KEY (entity_b_id) REFERENCES entities(id),
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id)
);
```

#### 12. `score_status_history`

Tracks changes in score status.

```sql
CREATE TABLE score_status_history (
    id INT PRIMARY KEY AUTO_INCREMENT,
    score_id INT NOT NULL,
    old_status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') NOT NULL,
    new_status ENUM('pending', 'computing', 'completed', 'failed', 'outdated') NOT NULL,
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason VARCHAR(255),
    FOREIGN KEY (score_id) REFERENCES scores(id)
);
```

#### 13. `scoring_metrics`

Performance metrics for scoring algorithms.

```sql
CREATE TABLE scoring_metrics (
    id INT PRIMARY KEY AUTO_INCREMENT,
    algorithm_id INT NOT NULL,
    metric_date DATE NOT NULL,
    computation_count INT DEFAULT 0,
    avg_computation_time_ms INT DEFAULT 0,
    success_rate DECIMAL(5,4) DEFAULT 0.0000,
    metadata JSON,
    FOREIGN KEY (algorithm_id) REFERENCES scoring_algorithms(id),
    UNIQUE KEY unique_algorithm_date (algorithm_id, metric_date)
);
```

## Views

### `latest_scores`

Returns the most recent completed score for each entity pair and algorithm combination.

```sql
CREATE VIEW latest_scores AS
SELECT
    s.id,
    s.entity_a_id,
    s.entity_b_id,
    s.algorithm_id,
    s.score_value,
    s.score_normalized,
    s.computed_at,
    s.confidence,
    sa.name as algorithm_name,
    ea.name as entity_a_name,
    eb.name as entity_b_name
FROM scores s
JOIN scoring_algorithms sa ON s.algorithm_id = sa.id
JOIN entities ea ON s.entity_a_id = ea.id
LEFT JOIN entities eb ON s.entity_b_id = eb.id
WHERE s.computed_at = (
    SELECT MAX(computed_at)
    FROM scores s2
    WHERE s2.entity_a_id = s.entity_a_id
    AND s2.entity_b_id = s.entity_b_id
    AND s2.algorithm_id = s.algorithm_id
)
AND s.status = 'completed';
```

### `score_trends`

Shows score changes over time with percentage changes.

```sql
CREATE VIEW score_trends AS
SELECT
    sh.score_id,
    sh.changed_at,
    sh.previous_score,
    sh.new_score,
    sh.change_reason,
    (sh.new_score - sh.previous_score) as score_change,
    ROUND((sh.new_score - sh.previous_score) / NULLIF(sh.previous_score, 0) * 100, 2) as percentage_change
FROM score_history sh
ORDER BY sh.changed_at DESC;
```

## Stored Procedures

### `CalculateScore`

Computes a score for an entity pair using a specific algorithm.

```sql
CREATE PROCEDURE CalculateScore(
    IN p_entity_a_id INT,
    IN p_entity_b_id INT,
    IN p_algorithm_id INT
)
```

**Parameters:**
- `p_entity_a_id` - ID of the first entity
- `p_entity_b_id` - ID of the second entity (nullable for single-entity scoring)
- `p_algorithm_id` - ID of the scoring algorithm to use

**Process:**
1. Creates a new score record with 'computing' status
2. Applies scoring rules and transformations
3. Updates the record with computed values
4. Creates score component records

## Triggers

### `update_score_timestamp`

Automatically updates the `updated_at` field when scores are modified.

### `limit_score_history`

Maintains only the last 100 history entries per score to prevent table bloat.

## Usage Examples

### Inserting Entities

```sql
-- Add a company entity
INSERT INTO entities (entity_type_id, name, description, metadata) VALUES
(1, 'TechCorp Inc.', 'Technology solutions provider',
 '{"industry": "Technology", "size": "medium", "location": "Seoul"}');

-- Add an opportunity entity
INSERT INTO entities (entity_type_id, name, description, metadata) VALUES
(2, 'AI Development Project', 'Artificial Intelligence research initiative',
 '{"sector": "Technology", "budget": "high", "timeline": "6_months"}');
```

### Adding Entity Attributes

```sql
-- Add attribute values for scoring
INSERT INTO entity_attributes (entity_id, criteria_id, value_numeric, value_text, source) VALUES
(1, 1, 150.5, NULL, 'manual'),  -- Distance: 150.5 km
(1, 3, 0.85, NULL, 'calculated'), -- Industry match: 0.85
(2, 5, 0.75, NULL, 'financial_api'); -- Revenue score: 0.75
```

### Querying Scores

```sql
-- Get latest scores for all company-opportunity pairs
SELECT * FROM latest_scores
WHERE entity_a_name LIKE '%Company%'
AND entity_b_name LIKE '%Project%';

-- Get score trends for a specific entity pair
SELECT * FROM score_trends
WHERE score_id IN (
    SELECT id FROM scores
    WHERE entity_a_id = 1 AND entity_b_id = 2
);
```

### Batch Score Computation

```sql
-- Queue batch computation for all company-opportunity pairs
INSERT INTO score_computations (job_type, entity_a_id, entity_b_id, algorithm_id, priority)
SELECT 'batch', c.id, o.id, 1, 100
FROM entities c, entities o
WHERE c.entity_type_id = 1 AND o.entity_type_id = 2;
```

## Performance Considerations

### Indexing Strategy

- Composite indexes on frequently queried column combinations
- Indexes on foreign key columns for join performance
- Indexes on timestamp columns for time-based queries

### Partitioning

For large datasets, consider partitioning the `scores` table by month:

```sql
ALTER TABLE scores PARTITION BY RANGE (YEAR(computed_at) * 100 + MONTH(computed_at)) (
    PARTITION p202401 VALUES LESS THAN (202402),
    PARTITION p202402 VALUES LESS THAN (202403),
    -- ... additional partitions
);
```

### Maintenance

- Regular cleanup of expired scores
- Archiving old score history
- Monitoring computation queue performance

## Security

- Use parameterized queries to prevent SQL injection
- Implement proper access controls at the application level
- Encrypt sensitive data in the `metadata` JSON fields
- Regular security audits of stored procedures

## Migration Strategy

The schema is designed for incremental deployment:

1. **Migration 001**: Core tables (`entity_types`, `criteria_categories`, `scoring_algorithms`, `scoring_criteria`, `entities`, `entity_attributes`, `scores`, `score_components`, `score_history`)

2. **Migration 002**: Scoring criteria and rules data

3. **Migration 003**: Supporting tables, views, stored procedures, and triggers

## Future Enhancements

- Machine learning model integration for dynamic scoring
- Real-time score updates via triggers
- Advanced analytics and reporting capabilities
- Integration with external data sources for automated attribute updates

## Troubleshooting

### Common Issues

1. **Score computation failures**: Check error messages in `scores.error_message` and computation logs
2. **Performance issues**: Monitor index usage and consider query optimization
3. **Data consistency**: Use transactions for bulk operations
4. **Storage growth**: Implement regular cleanup procedures

### Monitoring Queries

```sql
-- Check computation queue status
SELECT status, COUNT(*) as count FROM score_computations GROUP BY status;

-- Monitor algorithm performance
SELECT algorithm_id, AVG(computation_time_ms) as avg_time
FROM scoring_metrics
WHERE metric_date >= DATE_SUB(CURDATE(), INTERVAL 30 DAY)
GROUP BY algorithm_id;

-- Find outdated scores
SELECT COUNT(*) FROM scores WHERE status = 'outdated';
```