-- ============================================
-- GOLDMAN SACHS CONSUMER FINANCE CAPSTONE
-- SQL BUSINESS ANALYSIS
-- Dataset: 270,299 Personal Loans (2012–2019)
-- ============================================

USE goldman_sachs;

-- QUESTION 1: CUSTOMER DEMOGRAPHICS BY REGION

SELECT
    sr.region,
    COUNT(DISTINCT l.customer_id) AS total_customers,
    ROUND(AVG(c.annual_inc), 2) AS avg_income,
    SUM(l.grade IN ('A','B')) AS prime_customers,
    ROUND(100 * AVG(l.grade IN ('A','B')), 2) AS prime_pct,
    SUM(l.grade IN ('E','F','G')) AS subprime_customers,
    ROUND(100 * AVG(l.grade IN ('E','F','G')), 2) AS subprime_pct,
    RANK() OVER (
        ORDER BY AVG(l.grade IN ('A','B')) DESC
    ) AS prime_rank
FROM loan l
JOIN customer c
    ON l.customer_id = c.customer_id
JOIN state_region sr
    ON l.state = sr.state
GROUP BY sr.region
ORDER BY prime_rank;

-- QUESTION 2: PORTFOLIO HEALTH

SELECT
    loan_status,
    COUNT(*) AS total_loans,
    ROUND(COUNT(*) * 100.0 /
        (SELECT COUNT(*) FROM loan), 2) AS portfolio_pct
FROM loan
GROUP BY loan_status
ORDER BY total_loans DESC;

-- Overall portfolio metrics

SELECT
    COUNT(*) AS total_loans,
    SUM(loan_status IN ('Charged Off','Default')) AS bad_loans,
    SUM(loan_status IN ('Fully Paid','Charged Off','Default')) AS resolved_loans,
    ROUND(
        100.0 * SUM(loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan;


-- QUESTION 3: HIGH-RISK LOAN IDENTIFICATION

SELECT
    risk_category,
    COUNT(*) AS total_loans,
    ROUND(SUM(funded_amount), 2) AS funded_amount,
    SUM(loan_status IN ('Fully Paid','Charged Off','Default')) AS resolved_loans,
    SUM(loan_status IN ('Charged Off','Default')) AS bad_loans,
    ROUND(
        100.0 * SUM(loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM (
    SELECT *,
        CASE
            WHEN grade IN ('E','F','G')
                 OR annual_inc < 45000
                 OR loan_amount > 20000
                 OR installment * 12 / NULLIF(annual_inc, 0) > 0.15
                THEN 'High Risk'
            WHEN grade IN ('C','D') OR annual_inc < 60000
                THEN 'Medium Risk'
            ELSE 'Low Risk'
        END AS risk_category
    FROM loan l
    JOIN customer c USING (customer_id)
) AS risk_data
GROUP BY risk_category
ORDER BY FIELD(risk_category, 'High Risk', 'Medium Risk', 'Low Risk');

-- QUESTION 4: STATE PERFORMANCE

WITH state_data AS (
    SELECT
        state,
        COUNT(*) AS total_loans,
        SUM(loan_status IN ('Charged Off','Default')) AS bad_loans,
        SUM(loan_status IN ('Fully Paid','Charged Off','Default')) AS resolved_loans,
        AVG(loan_amount) AS avg_loan_amount,
        AVG(int_rate) AS avg_interest_rate
    FROM loan
    GROUP BY state
    HAVING COUNT(*) >= 500
),
ranked AS (
    SELECT *,
        ROUND(100.0 * bad_loans / NULLIF(resolved_loans, 0), 2) AS bad_rate,
        ROW_NUMBER() OVER (ORDER BY bad_loans / resolved_loans) AS lowest_rank,
        ROW_NUMBER() OVER (ORDER BY bad_loans / resolved_loans DESC) AS highest_rank
    FROM state_data
)
SELECT
    state, total_loans, bad_loans, resolved_loans,
    bad_rate,
    ROUND(avg_loan_amount, 2) AS avg_loan_amount,
    ROUND(avg_interest_rate * 100, 2) AS avg_interest_rate_pct
FROM ranked
WHERE lowest_rank <= 5 OR highest_rank <= 5
ORDER BY bad_rate;

-- QUESTION 5A: YEARLY LOAN COUNT AND FUNDING

SELECT
    issue_year,
    COUNT(*) AS total_loans,
    ROUND(SUM(funded_amount), 2) AS total_funded_amount
FROM loan
GROUP BY issue_year
ORDER BY issue_year;

-- QUESTION 5B: YEAR-OVER-YEAR GROWTH

SELECT
    issue_year,
    total_loans,
    ROUND(100 * (total_loans - prev_loans) /
        NULLIF(prev_loans, 0), 2) AS loan_growth_pct,
    total_funded_amount,
    ROUND(100 * (total_funded_amount - prev_funding) /
        NULLIF(prev_funding, 0), 2) AS funding_growth_pct
FROM (
    SELECT
        issue_year,
        COUNT(*) AS total_loans,
        SUM(funded_amount) AS total_funded_amount,
        LAG(COUNT(*)) OVER (ORDER BY issue_year) AS prev_loans,
        LAG(SUM(funded_amount)) OVER (ORDER BY issue_year) AS prev_funding
    FROM loan
    GROUP BY issue_year
) AS yearly_data
ORDER BY issue_year;

-- QUESTION 6A: REPAYMENT BY HOME OWNERSHIP

SELECT
    c.home_ownership,
    COUNT(*) AS total_loans,
    ROUND(AVG(l.loan_amount), 2) AS avg_loan_amount,
    ROUND(
        100.0 * SUM(l.loan_status = 'Fully Paid') /
        NULLIF(SUM(l.loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS repayment_rate_pct,
    ROUND(
        100.0 * SUM(l.loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(l.loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan l
JOIN customer c ON l.customer_id = c.customer_id
GROUP BY c.home_ownership
ORDER BY repayment_rate_pct DESC;

-- QUESTION 6B: REPAYMENT BY VERIFICATION STATUS

SELECT
    c.verification_status,
    COUNT(*) AS total_loans,
    ROUND(AVG(l.loan_amount), 2) AS avg_loan_amount,
    ROUND(
        100.0 * SUM(l.loan_status = 'Fully Paid') /
        NULLIF(SUM(l.loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS repayment_rate_pct,
    ROUND(
        100.0 * SUM(l.loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(l.loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan l
JOIN customer c ON l.customer_id = c.customer_id
GROUP BY c.verification_status
ORDER BY repayment_rate_pct DESC;

-- QUESTION 7A: INTEREST RATE BY GRADE

SELECT
    grade,
    COUNT(*) AS total_loans,
    ROUND(AVG(int_rate) * 100, 2) AS avg_interest_rate_pct,
    ROUND(
        100.0 * SUM(loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan
GROUP BY grade
ORDER BY grade;

-- QUESTION 7B: INTEREST RATE BY PURPOSE

SELECT
    purpose,
    COUNT(*) AS total_loans,
    ROUND(AVG(int_rate) * 100, 2) AS avg_interest_rate_pct,
    ROUND(
        100.0 * SUM(loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan
GROUP BY purpose
ORDER BY total_loans DESC;

-- QUESTION 7C: INTEREST RATE BY REGION

SELECT
    sr.region,
    COUNT(*) AS total_loans,
    ROUND(AVG(l.int_rate) * 100, 2) AS avg_interest_rate_pct,
    ROUND(
        100.0 * SUM(l.loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(l.loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan l
JOIN state_region sr ON l.state = sr.state
GROUP BY sr.region
ORDER BY avg_interest_rate_pct DESC;

-- QUESTION 8A: LOAN PURPOSE ANALYSIS

SELECT
    purpose,
    COUNT(*) AS total_loans,
    ROUND(SUM(funded_amount), 2) AS total_funded_amount,
    ROUND(
        100.0 * SUM(loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan
GROUP BY purpose
ORDER BY total_funded_amount DESC;

-- QUESTION 8B: PRINCIPAL LOST BY PURPOSE

SELECT
    purpose,
    ROUND(SUM(funded_amount), 2) AS principal_lost,
    ROUND(
        100.0 * SUM(funded_amount) /
        (SELECT SUM(funded_amount)
         FROM loan
         WHERE loan_status IN ('Charged Off','Default')),
        2
    ) AS share_of_total_loss_pct
FROM loan
WHERE loan_status IN ('Charged Off','Default')
GROUP BY purpose
ORDER BY principal_lost DESC;

    -- QUESTION 8C: RANK LOAN PURPOSES

SELECT
    purpose,
    COUNT(*) AS total_loans,
    ROUND(SUM(funded_amount), 2) AS total_funded_amount,
    RANK() OVER (ORDER BY COUNT(*) DESC) AS loan_count_rank,
    RANK() OVER (ORDER BY SUM(funded_amount) DESC) AS funding_rank
FROM loan
GROUP BY purpose
ORDER BY loan_count_rank;

-- QUESTION 9: INCOME VS DEFAULT

SELECT
    CASE
        WHEN c.annual_inc < 45000 THEN 'Below 45K'
        WHEN c.annual_inc < 60000 THEN '45K-60K'
        WHEN c.annual_inc < 75000 THEN '60K-75K'
        WHEN c.annual_inc < 100000 THEN '75K-100K'
        ELSE '100K+'
    END AS income_band,
    COUNT(*) AS total_loans,
    ROUND(AVG(l.loan_amount), 2) AS avg_loan_amount,
    ROUND(AVG(l.int_rate) * 100, 2) AS avg_interest_rate_pct,
    ROUND(AVG(l.installment * 12 / NULLIF(c.annual_inc, 0)) * 100, 2) AS avg_pti_pct,
    ROUND(
        100.0 * SUM(l.loan_status IN ('Charged Off','Default')) /
        NULLIF(SUM(l.loan_status IN ('Fully Paid','Charged Off','Default')), 0),
        2
    ) AS bad_loan_rate_pct
FROM loan l
JOIN customer c ON l.customer_id = c.customer_id
GROUP BY income_band
ORDER BY MIN(c.annual_inc);

-- QUESTION 10A: DELINQUENT LOANS BY STATUS

SELECT
    loan_status,
    COUNT(*) AS total_loans,
    ROUND(SUM(funded_amount), 2) AS amount_at_risk
FROM loan
WHERE loan_status IN (
    'In Grace Period',
    'Late (16-30 days)',
    'Late (31-120 days)'
)
GROUP BY loan_status
ORDER BY total_loans DESC;

-- QUESTION 10B: DELINQUENT LOAN SEVERITY RANKING

SELECT *
FROM (
    SELECT
        l.loan_id,
        l.customer_id,
        l.state,
        l.grade,
        l.loan_amount,
        l.installment,
        ROUND(l.installment * 12 / NULLIF(c.annual_inc, 0) * 100, 2) AS PTI_pct,
        l.loan_status,
        DENSE_RANK() OVER (
            PARTITION BY l.state
            ORDER BY
                CASE
                    WHEN l.loan_status = 'Late (31-120 days)' THEN 1
                    WHEN l.loan_status = 'Late (16-30 days)' THEN 2
                    ELSE 3
                END,
                l.funded_amount DESC
        ) AS severity_rank
    FROM loan l
    JOIN customer c ON l.customer_id = c.customer_id
    WHERE l.loan_status IN (
        'In Grace Period',
        'Late (16-30 days)',
        'Late (31-120 days)'
    )
) AS ranked
WHERE severity_rank <= 10
ORDER BY state, severity_rank;